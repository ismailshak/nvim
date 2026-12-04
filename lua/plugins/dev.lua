local mappings = require("custom.mappings")
local settings = require("custom.settings")
local icons = require("utils.icons")
local ui = require("utils.ui")

-- Core plugins used when actually typing/navigating

return {
	-- Detect tabstop and shiftwidth automatically
	{ "tpope/vim-sleuth", event = { "BufReadPost", "BufNewFile" } },

	-- Move around the buffers
	{
		url = "https://codeberg.org/andyg/leap.nvim",
		lazy = false, -- Handled by plugin
		config = function()
			mappings.leap()
			require("leap").init_hl()
		end,
	},

	-- GitHub Copilot
	{
		"zbirenbaum/copilot.lua",
		enabled = settings.get().copilot,
		cmd = "Copilot",
		keys = { "<leader>cd", "<leader>ce" },
		event = "VeryLazy",
		opts = {
			panel = {
				auto_refresh = true,
			},
			suggestion = {
				auto_trigger = true,
				accept = true, -- TAB mapping is defined inside `cmp`s "Tab" mapping
				keymap = {
					accept = "<M-a>",
					accept_word = "<M-w>",
					accept_line = "<M-l>",
					next = "<M-]>",
					prev = "<M-[>",
					dismiss = "<C-]>",
				},
			},
		},
		config = function(_, opts)
			mappings.copilot()
			require("copilot").setup(opts)
		end,
	},
	{
		"olimorris/codecompanion.nvim",
		enabled = settings.get().copilot,
		lazy = false,
		dependencies = {
			"nvim-lua/plenary.nvim",
			"nvim-treesitter/nvim-treesitter",
			"j-hui/fidget.nvim",
		},
		init = function()
			require("utils.tools.codecompanion"):init()
		end,
		opts = {
			display = {
				chat = {
					intro_message = "",
					show_header_separator = false,
					start_in_insert_mode = true,
					window = {
						opts = {
							number = false,
							signcolumn = "no",
						},
					},
				},
			},
			adapters = {
				http = {
					copilot = function()
						return require("codecompanion.adapters").extend("copilot", {
							schema = {
								model = {
									default = "claude-sonnet-4.6",
								},
							},
						})
					end,
				},
			},
			interactions = {
				chat = {
					adapter = "copilot",
					roles = {
						llm = function(adapter)
							return icons.copilot.response .. "  " .. adapter.formatted_name
						end,
						user = icons.copilot.prompt,
					},
				},
			},
		},
		config = function(_, opts)
			mappings.codecompanion()
			require("codecompanion").setup(opts)
		end,
	},

	-- Moving code around
	{
		"nvim-mini/mini.move",
		event = "VeryLazy",
		-- The defaults are Alt + hjkl in Visual and Normal mode
		opts = {},
	},

	-- Automatically close brackets
	{
		"windwp/nvim-autopairs",
		event = "InsertEnter",
		opts = {
			check_ts = true,
			disable_filetype = { "TelescopePrompt", "spectre_panel", "dashboard", "NvimTree", "term" },
			fast_wrap = {
				map = "<M-e>",
				chars = { "{", "[", "(", '"', "'" },
				pattern = string.gsub([[ [%'%"%)%>%]%)%}%,] ]], "%s+", ""),
				offset = 0, -- Offset from pattern match
				end_key = "$",
				keys = "qwertyuiopzxcvbnmasdfghjkl",
				check_comma = true,
				highlight = "PmenuSel",
				highlight_grey = "LineNr",
			},
		},
	},

	-- Surround utility like "change surrounding quotes" or "delete surrounding quotes"
	{
		"kylechui/nvim-surround", -- surround utility
		event = "VeryLazy",
		opts = {},
	},

	-- A more powerful undo mechanism
	{
		"mbbill/undotree",
		cmd = "UndotreeToggle",
		keys = "<leader>uu",
		config = function()
			mappings.undotree()

			vim.g.undotree_WindowLayout = 4
			vim.g.undotree_SetFocusWhenToggle = 1
		end,
	},

	-- `gx` to open links in the browser (since I have netrw disabled)
	{
		"chrishrb/gx.nvim",
		keys = { { "gx", "<cmd>Browse<cr>", mode = { "n", "x" } } },
		cmd = { "Browse" },
		dependencies = { "nvim-lua/plenary.nvim" },
		submodules = false, -- repo has git submodules that are only used for tests
		opts = {
			handler_options = {
				search_engine = "duckduckgo",
			},
		},
	},

	-- Autocompletion
	{
		"saghen/blink.cmp",
		event = { "InsertEnter", "CmdlineEnter" },
		version = "1.*", -- release tags to download pre-built binaries
		-- build = "cargo build --release", -- temporarily build from source until draw support is released
		dependencies = "rafamadriz/friendly-snippets",
		opts = {
			appearance = {
				nerd_font_variant = "mono",
				kind_icons = icons.kinds,
			},
			completion = {
				trigger = {
					show_on_insert_on_trigger_character = false,
				},
				list = {
					selection = { preselect = false, auto_insert = true },
				},
				menu = {
					min_width = 15,
					max_height = 10,
					border = "rounded",
					draw = {
						padding = 1,
						gap = 1,
						columns = { { "kind_icon" }, { "label", "label_description", gap = 1 } },
						components = {
							kind_icon = {
								ellipsis = false,
								text = ui.kind_icon_text,
								highlight = ui.kind_icon_highlight,
							},
							label = {
								width = { fill = true, max = 60 },
							},
							label_description = {
								ellipsis = true,
								width = { fill = false, max = 30 },
								highlight = "BlinkCmpLabelDescription",
							},
						},
					},
				},
				documentation = {
					auto_show = true,
					auto_show_delay_ms = 200,
					window = {
						min_width = 10,
						max_width = 60,
						max_height = 20,
						border = "rounded", -- gutter will be disabled when border ~= 'none'
						scrollbar = true,
					},
				},
			},
			sources = {
				per_filetype = {
					lua = { inherit_defaults = true, "lazydev" },
				},
				providers = {
					lazydev = {
						name = "LazyDev",
						module = "lazydev.integrations.blink",
						score_offset = 100,
					},
					snippets = {
						name = "Snippets",
						opts = {
							extended_filetypes = {
								javascriptreact = { "javascript" },
								typescriptreact = { "typescript" },
							},
						},
					},
				},
			},
			keymap = {
				["<C-space>"] = { "show", "show_documentation", "hide_documentation" },
				["<C-e>"] = { "hide", "fallback" },
				["<CR>"] = { "accept", "fallback" },
				["<Tab>"] = {
					function(cmp)
						if cmp.snippet_active() then
							return cmp.snippet_forward()
						else
							return cmp.select_next()
						end
					end,
					"fallback",
				},
				["<S-Tab>"] = {
					function(cmp)
						if cmp.snippet_active() then
							return cmp.snippet_backward()
						else
							return cmp.select_prev()
						end
					end,
					"fallback",
				},
				["<C-p>"] = { "select_prev", "fallback" },
				["<C-n>"] = { "select_next", "fallback" },
				["<C-b>"] = { "scroll_documentation_up", "fallback" },
				["<C-f>"] = { "scroll_documentation_down", "fallback" },
			},
		},
		opts_extend = { "sources.default" },
	},

	{
		-- Ctrl+h/j/k/l move across Neovim splits, then into the next herdr or tmux pane.
		-- Not lazy because setup() writes the file herdr checks to forward these keys to Neovim
		"aimdevlee/herdr-nvim-nav",
		lazy = false,
		-- Installs the herdr plugin at the checked-out commit so lazy-lock.json owns both sides
		build = 'command -v herdr >/dev/null || exit 0; herdr plugin install aimdevlee/herdr-nvim-nav --ref "$(git rev-parse HEAD)" --yes',
		dependencies = {
			{
				"christoomey/vim-tmux-navigator",
				-- herdr-nvim-nav maps Ctrl+h/j/k/l itself
				init = function()
					vim.g.tmux_navigator_no_mappings = 1
				end,
			},
		},
		config = function()
			-- The default keymaps also take Ctrl+arrows, overriding the Ctrl+Left/Right WORD motions
			require("herdr-nvim-nav").setup({
				keymaps = { left = { "<C-h>" }, down = { "<C-j>" }, up = { "<C-k>" }, right = { "<C-l>" } },
			})
		end,
	},
}
