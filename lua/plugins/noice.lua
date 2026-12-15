return {
	{
		"folke/noice.nvim",
		event = "VeryLazy",
		dependencies = { "MunifTanjim/nui.nvim" },
		opts = {
			cmdline = {
				view = "cmdline_popup",
				format = {
					cmdline = { icon = "", title = " Command " },
					search_down = {
						kind = "search",
						pattern = "^/",
						icon = " ",
						title = " Search ",
						lang = "regex",
					},
					search_up = {
						kind = "search",
						pattern = "^%?",
						icon = " ",
						title = " Search ",
						lang = "regex",
					},
				},
			},
			messages = {
				enabled = true,
				view = "notify",
				view_error = "notify",
				view_warn = "notify",
				view_history = "messages",
				view_search = "virtualtext",
			},
			popupmenu = { enabled = false },
			notify = { enabled = false },
			presets = {
				lsp_doc_border = true,
			},
			views = {
				cmdline_popup = {
					position = { row = "20%", col = "50%" },
					size = { min_width = 60, width = "auto", height = "auto" },
				},
				hover = {
					size = { max_height = 24, max_width = 140 },
				},
			},
			lsp = {
				override = {
					["vim.lsp.util.convert_input_to_markdown_lines"] = true,
					["vim.lsp.util.stylize_markdown"] = true,
				},
				progress = { enabled = true },
			},
		},
	},
}
