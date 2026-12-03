local icons = require("utils.icons")

return {
	{
		"MeanderingProgrammer/render-markdown.nvim",
		dependencies = { "nvim-treesitter/nvim-treesitter", "nvim-tree/nvim-web-devicons" },
		ft = { "markdown", "codecompanion" },
		---@module 'render-markdown'
		---@type render.md.UserConfig
		opts = {
			file_types = { "markdown", "codecompanion" },
			render_modes = true,
			anti_conceal = { disabled_modes = { "n", "c" } },
			-- conceallevel 0 applies to windows render-markdown is not rendering, such as codediff panes. Without it,
			-- render-markdown sets them to the conceallevel of the window it loaded in.
			win_options = { conceallevel = { default = 0 }, concealcursor = { rendered = "nc" } },
			-- Called before render-markdown first renders a buffer, so a markdown file first loaded in a codediff pane never
			-- renders
			on = {
				attach = function(ctx)
					require("utils.tools.codediff").disable_markdown_rendering(ctx.buf)
				end,
			},
			completions = { blink = { enabled = true } },
			sign = {
				enabled = false,
			},
			code = {
				border = "thick",
				position = "right",
				width = "full",
				right_pad = 5,
			},
			heading = {
				icons = {
					icons.markdown.h1,
					icons.markdown.h2,
					icons.markdown.h3,
					icons.markdown.h4,
					icons.markdown.h5,
					icons.markdown.h6,
				},
				position = "inline",
			},
			overrides = {
				buftype = {
					nofile = {
						code = { language_icon = false, language_name = false, border = "thin" },
					},
				},
				filetype = {
					codecompanion = {
						code = {
							left_margin = 1,
							left_pad = 1,
							border = "thick",
							position = "left",
							width = "full",
							language_icon = true,
							language_name = true,
						},
						heading = {
							position = "inline",
							-- The chat window sets the prompt headers as h2s
							-- so I'm resetting the header levels here
							-- so that it appears like prompt headers
							-- are separated from the rest of the text
							icons = {
								"",
								"",
								icons.markdown.h1,
								icons.markdown.h2,
								icons.markdown.h3,
								icons.markdown.h4,
							},
							-- visually separating prompt headers from the
							-- rest of the text
							backgrounds = {
								"RenderMarkdownH1Bg",
								"RenderMarkdownH2Bg",
								"",
								"",
								"",
								"",
							},
						},
					},
				},
			},
		},
	},
}
