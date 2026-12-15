return {
	{
		"nvim-mini/mini.icons",
		lazy = false,
		priority = 850,
		opts = {},
		config = function(_, opts)
			require("mini.icons").setup(opts)
			require("mini.icons").mock_nvim_web_devicons()
		end,
	},
	{
		"nvim-lualine/lualine.nvim",
		lazy = false,
		config = function()
			local palette = require("mistcode.themes")

			local function mistcode_theme()
				local p = palette.get()
				local r, s = p.r, p.s
				local light = p.appearance == "light"
				local function sect(bg, fg, extra)
					return vim.tbl_extend("force", { bg = bg, fg = fg }, extra or {})
				end
				local function build(pill)
					return {
						a = sect(pill.bg, pill.fg, { gui = "bold" }),
						b = sect(r.surface, r.text),
						c = sect(r.canvas, r.text),
						x = sect(r.surface, r.textMuted),
						y = sect(r.surface, r.textMuted),
						z = sect(r.surface, r.text),
					}
				end
				local pills = {
					normal = { bg = r.accent, fg = r.accentForeground },
					insert = { bg = s.string, fg = light and "#ffffff" or r.canvas },
					visual = { bg = s.type, fg = light and "#ffffff" or r.canvas },
					replace = { bg = r.error, fg = "#ffffff" },
					command = { bg = r.warning, fg = r.searchMatchActiveForeground },
					terminal = { bg = s.number, fg = light and "#ffffff" or r.canvas },
				}
				local theme = {}
				for mode, pill in pairs(pills) do
					theme[mode] = build(pill)
				end
				theme.inactive = {
					a = sect(r.surface, r.textMuted),
					b = sect(r.surface, r.textMuted),
					c = sect(r.canvas, r.textMuted),
					x = sect(r.surface, r.textMuted),
					y = sect(r.surface, r.textMuted),
					z = sect(r.surface, r.textMuted),
				}
				return theme
			end

			require("lualine").setup({
				options = {
					theme = mistcode_theme,
					component_separators = { left = "", right = "│" },
					section_separators = { left = "", right = "" },
					disabled_filetypes = {
						statusline = { "snacks_dashboard" },
					},
					globalstatus = true,
					refresh = { statusline = 100 },
				},
				sections = {
					lualine_a = { "mode" },
					lualine_b = {
						{
							"branch",
							icon = "",
							on_click = function()
								require("mistcode.branches").select()
							end,
						},
						{ "diff", symbols = { added = " ", modified = "󰝤 ", removed = " " } },
						{
							"diagnostics",
							symbols = { error = "󰅚 ", warn = "󰀪 ", info = "󰋽 ", hint = "󰌶 " },
						},
					},
					lualine_c = {
						{
							"filename",
							path = 1,
							newfile_status = true,
							symbols = {
								modified = " ●",
								readonly = " 󰌾",
								unnamed = "[Untitled]",
								newfile = "[New]",
							},
						},
					},
					lualine_x = { "filetype", "encoding", "fileformat" },
					lualine_y = { "progress" },
					lualine_z = { "location" },
				},
				inactive_sections = {
					lualine_a = {},
					lualine_b = {},
					lualine_c = { { "filename", path = 1 } },
					lualine_x = { "location" },
					lualine_y = {},
					lualine_z = {},
				},
				extensions = { "lazy", "quickfix" },
			})
		end,
	},
	{
		"akinsho/bufferline.nvim",
		lazy = false,
		version = "*",
		dependencies = { "nvim-mini/mini.icons" },
		opts = {
			options = {
				mode = "buffers",
				numbers = "none",
				close_icon = "",
				buffer_close_icon = "󰅖",
				modified_icon = "●",
				close_modified = false,
				show_buffer_icons = true,
				show_buffer_close_icons = true,
				show_close_icon = false,
				show_tab_indicators = true,
				show_duplicate_prefix = true,
				duplicates_across_groups = true,
				max_name_length = 32,
				max_prefix_length = 28,
				tab_size = 22,
				persist_buffer_sort = true,
				separator_style = "thin",
				indicator = { style = "underline" },
				always_show_bufferline = true,
				offsets = {
					{
						filetype = "snacks_layout_box",
						text = "  Explorer",
						text_align = "left",
						highlight = "BufferLineOffset",
						separator = true,
					},
				},
			},
		},
	},
	{
		"folke/which-key.nvim",
		lazy = false,
		opts = {
			preset = "classic",
			win = {
				border = "rounded",
				padding = { 1, 2 },
			},
			layout = {
				width = { min = 20, max = 50 },
				spacing = 3,
			},
			spec = {
				{ "<leader>b", group = "Buffers" },
				{ "<leader>c", group = "Code / Colorscheme" },
				{ "<leader>f", group = "Find" },
				{ "<leader>g", group = "Git" },
				{ "<leader>h", group = "Help / Docs" },
				{ "<leader>l", group = "Lazy / Lazygit" },
				{ "<leader>m", group = "Markdown" },
				{ "<leader>o", group = "OpenCode" },
				{ "<leader>s", group = "Save / Replace" },
				{ "<leader>t", group = "Terminal" },
				{ "<leader>z", group = "Zen" },
			},
		},
	},
}
