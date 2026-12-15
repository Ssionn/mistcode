return {
	{
		"MeanderingProgrammer/render-markdown.nvim",
		lazy = false,
		dependencies = { "nvim-mini/mini.icons", "nvim-treesitter/nvim-treesitter" },
		opts = {
			-- Raw markdown by default; toggle the rendered viewer per buffer.
			enabled = false,
			render_modes = { "n", "c", "t" },
			file_types = { "markdown" },
			heading = {
				sign = false,
				width = "full",
				border = false,
				icons = { "󰼏 ", "󰼐 ", "󰼑 ", "󰎲 ", "󰎯 ", "󰎴 " },
			},
			code = {
				border = "thin",
				sign = false,
				width = "full",
				language = true,
				language_icon = true,
				language_name = true,
			},
			bullet = {
				icons = { "●", "○", "◆", "◇" },
			},
			pipe_table = {
				cell = "padded",
				border_enabled = true,
			},
			quote = { icon = "▋" },
			latex = { enabled = false },
			completions = { lsp = { enabled = false } },
		},
	},
}
