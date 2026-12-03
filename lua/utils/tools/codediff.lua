local M = {}

-- Names for the merge stages git keeps in the index during a conflict
local MERGE_STAGES = {
	[":1"] = "Base",
	[":2"] = "Ours (Current)",
	[":3"] = "Theirs (Incoming)",
}

---Returns the revision of a file codediff read from git, shortened for display: "index" for the staged version, the
---merge stage name during a conflict, the first 7 characters of a commit hash, or the ref as written. Returns nil for
---any other buffer.
---@param bufnr integer
---@return string?
function M.revision(bufnr)
	-- codediff names a file read from git codediff:///<repository root>///<revision>/<path in the repository>
	local revision = vim.api.nvim_buf_get_name(bufnr):match("^codediff:///.-///([^/]+)/")
	if revision == ":0" then
		return "index"
	elseif MERGE_STAGES[revision] then
		return MERGE_STAGES[revision]
	elseif revision and revision:match("^%x+$") then
		return revision:sub(1, 7)
	end
	return revision
end

---Renders barbecue's winbar on every pane of a codediff tab. codediff clears the winbars of the two diff panes on
---every window and buffer change, so that a winbar on one pane does not push its lines out of line with the other.
---barbecue's own autocmds then render only the current window. Rendering all of them keeps the panes aligned.
---@param tabpage integer
local function update_winbars(tabpage)
	-- get_session is not in codediff's documented API. lazy-lock.json pins the version this was written against.
	local session = require("codediff.ui.lifecycle").get_session(tabpage)
	if session == nil then
		return
	end

	local barbecue = require("barbecue.ui")
	-- An added or deleted file has only one diff pane, and only the merge conflict view has a result pane. The
	-- missing windows are nil.
	local panes = { original = session.original_win, modified = session.modified_win, result = session.result_win }
	for _, win in pairs(panes) do
		if vim.api.nvim_win_is_valid(win) then
			barbecue.update(win)
		end
	end
end

function M.setup_winbars()
	local group = vim.api.nvim_create_augroup("CodeDiffWinbars", { clear = true })
	local function schedule_update_winbars()
		-- Scheduled so it runs after codediff's own autocmds for the same event clear the winbars
		vim.schedule(function()
			update_winbars(vim.api.nvim_get_current_tabpage())
		end)
	end
	vim.api.nvim_create_autocmd({ "BufWinEnter", "BufEnter", "WinEnter", "FileType" }, {
		group = group,
		callback = schedule_update_winbars,
	})
	vim.api.nvim_create_autocmd("User", {
		group = group,
		pattern = { "CodeDiffOpen", "CodeDiffFileSelect" },
		callback = schedule_update_winbars,
	})
end

-- Set of tab page handles that hold a codediff session
local diff_tabs = {}
-- Set of buffer numbers this module turned render-markdown off in
local disabled = {}

---Returns whether the current tab holds a codediff session and shows the buffer in one of its split windows. Floating
---windows are left out so that markdown LSP hovers in a codediff tab still render.
---@param buf integer
---@return boolean
local function shown_in_current_diff(buf)
	local tab = vim.api.nvim_get_current_tabpage()
	if not diff_tabs[tab] then
		return false
	end
	for _, win in ipairs(vim.fn.win_findbuf(buf)) do
		if vim.api.nvim_win_get_tabpage(win) == tab and vim.api.nvim_win_get_config(win).relative == "" then
			return true
		end
	end
	return false
end

---Turns render-markdown on or off in the buffer and redraws it before returning. set_buf alone redraws in a
---vim.schedule callback that runs after the next screen redraw. render-markdown drops that callback while an earlier
---update for the buffer is still queued. The earlier update does nothing if its window has closed.
---@param buf integer
---@param enabled boolean
local function set_rendering(buf, enabled)
	-- render-markdown's public set_buf only acts on the current buffer. core.manager and core.ui are not in its
	-- documented API. lazy-lock.json pins the version this was written against.
	require("render-markdown.core.manager").set_buf(buf, enabled)
	local win = vim.api.nvim_get_current_win()
	if vim.api.nvim_win_get_buf(win) ~= buf then
		win = vim.fn.win_findbuf(buf)[1]
	end
	if win ~= nil then
		require("render-markdown.core.ui").updater.new(buf, win, true):run()
	end
end

---Turns render-markdown off in the buffer if a codediff pane in the current tab shows it. render-markdown skips windows
---with 'diff' set, but codediff does not set 'diff'. render-markdown's on/off state is per buffer, so it is set for the
---current tab only. Entering another tab, such as the one codediff's gf opens the file in, turns it back on.
---@param buf integer
function M.disable_markdown_rendering(buf)
	-- render-markdown's on.attach option calls this again for a buffer it attaches to later
	if disabled[buf] or package.loaded["render-markdown.core.manager"] == nil or not shown_in_current_diff(buf) then
		return
	end
	-- A buffer that is already off is skipped so that it stays off after the diff. render-markdown's state module is not
	-- in its documented API either.
	if require("render-markdown.core.manager").attached(buf) and require("render-markdown.state").get(buf).enabled then
		set_rendering(buf, false)
		disabled[buf] = true
	end
end

---Turns render-markdown back on in each buffer this module turned off, unless the current tab is a codediff tab that
---still shows it.
local function enable_markdown_rendering()
	for tab in pairs(diff_tabs) do
		if not vim.api.nvim_tabpage_is_valid(tab) then
			diff_tabs[tab] = nil
		end
	end
	for buf in pairs(disabled) do
		if not vim.api.nvim_buf_is_valid(buf) then
			disabled[buf] = nil
		elseif not shown_in_current_diff(buf) then
			set_rendering(buf, true)
			disabled[buf] = nil
		end
	end
end

local function disable_in_current_tab()
	for _, win in ipairs(vim.api.nvim_tabpage_list_wins(0)) do
		M.disable_markdown_rendering(vim.api.nvim_win_get_buf(win))
	end
end

function M.setup_markdown_rendering()
	local group = vim.api.nvim_create_augroup("CodeDiffMarkdownRendering", { clear = true })
	-- Scheduled so the buffer has left the window on BufWinLeave and WinClosed.
	local schedule_enable = vim.schedule_wrap(enable_markdown_rendering)

	-- CodeDiffOpen fires with the new tab current, after codediff has put the files in the panes. For :CodeDiff file it
	-- fires before codediff registers its session, so diff_tabs is kept here instead of reading codediff's sessions.
	vim.api.nvim_create_autocmd("User", {
		group = group,
		pattern = "CodeDiffOpen",
		callback = function(args)
			diff_tabs[args.data.tabpage] = true
			disable_in_current_tab()
		end,
	})
	vim.api.nvim_create_autocmd("User", {
		group = group,
		pattern = "CodeDiffClose",
		callback = function(args)
			diff_tabs[args.data.tabpage] = nil
			enable_markdown_rendering()
		end,
	})
	vim.api.nvim_create_autocmd("TabEnter", {
		group = group,
		callback = function()
			enable_markdown_rendering()
			disable_in_current_tab()
		end,
	})
	-- BufWinEnter turns rendering off for a file selected in the explorer. The scheduled call turns it back on for the
	-- file it replaced. That file gets no BufWinLeave if another window still shows it.
	vim.api.nvim_create_autocmd("BufWinEnter", {
		group = group,
		callback = function(args)
			M.disable_markdown_rendering(args.buf)
			schedule_enable()
		end,
	})
	vim.api.nvim_create_autocmd({ "BufWinLeave", "WinClosed" }, {
		group = group,
		callback = schedule_enable,
	})
end

---Opens codediff on the argument list: the repository's changes when it is empty, otherwise its two files or two
---directories. codediff's q quits nvim, because this is for starting nvim from the shell, as in `nvim a b +DiffArgs`.
---The paths are read from the argument list because :CodeDiff splits a typed argument string on spaces in file names.
function M.diff_args()
	local argc = vim.fn.argc()
	if argc ~= 0 and argc ~= 2 then
		vim.notify(string.format("DiffArgs needs 0 or 2 paths in the argument list, got %d", argc), vim.log.levels.ERROR)
		return
	end

	-- persistence.nvim would save this nvim as the session for the working directory when it quits
	require("persistence").stop()

	if argc == 0 then
		vim.cmd.CodeDiff("--exit-on-close")
		return
	end

	local a, b = vim.fn.argv(0), vim.fn.argv(1)
	local mode = (vim.fn.isdirectory(a) == 1 and vim.fn.isdirectory(b) == 1) and "dir" or "file"
	vim.cmd.CodeDiff({ args = { "--exit-on-close", mode, a, b } })
end

return M
