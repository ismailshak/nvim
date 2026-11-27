local api = require("utils.api")

vim.opt_local.wrap = true -- Wrap lines
vim.opt_local.linebreak = true -- Wrap at whole words, not letters
vim.opt_local.breakindent = true -- Match indentation when wrapping line
-- conceallevel/concealcursor are managed by render-markdown.nvim

api.nmap("j", "gj", "Move down 1 wrapped line", { buf = 0 })
api.nmap("k", "gk", "Move up 1 wrapped line", { buf = 0 })
