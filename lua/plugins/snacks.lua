return {
	{
		"folke/snacks.nvim",
		priority = 900,
		lazy = false,
		dependencies = { "nvim-mini/mini.icons" },
		opts = {
			bigfile = { enabled = true },
			quickfile = { enabled = true },
			input = {
				enabled = true,
				win = {
					width = function()
						return math.min(96, math.max(60, math.floor(vim.o.columns * 0.42)))
					end,
				},
			},
			scroll = { enabled = true },
			indent = {
				enabled = true,
				animate = { enabled = true },
				chunk = { enabled = true },
			},
			notifier = {
				enabled = true,
				timeout = 3000,
				style = "fancy",
				top_down = true,
			},
			explorer = {
				enabled = true,
				replace_netrw = true,
			},
			picker = {
				enabled = true,
				ui_select = true,
				layout = {
					preset = function()
						return vim.o.columns >= 120 and "mistcode" or "vertical"
					end,
				},
				layouts = {
					-- Big-screen layout: uses nearly the full editor with a roomier preview.
					mistcode = {
						layout = {
							box = "horizontal",
							width = function()
								return math.min(vim.o.columns - 4, math.max(120, math.floor(vim.o.columns * 0.94)))
							end,
							min_width = 110,
							height = function()
								return math.max(18, vim.o.lines - 4)
							end,
							min_height = 16,
							{
								box = "vertical",
								border = true,
								title = "{title} {live} {flags}",
								{ win = "input", height = 1, border = "bottom" },
								{ win = "list", border = "none" },
							},
							{ win = "preview", title = "{preview}", border = true, width = 0.6 },
						},
					},
					opencode_palette = {
						preview = false,
						layout = {
							backdrop = false,
							box = "vertical",
							border = true,
							title = "{title} {live} {flags}",
							title_pos = "center",
							row = 0.22,
							width = function()
								return math.min(84, math.max(64, math.floor(vim.o.columns * 0.42)))
							end,
							min_width = 60,
							height = function()
								return math.max(7, math.min(10, vim.o.lines - 6))
							end,
							min_height = 7,
							{ win = "input", height = 1, border = "bottom" },
							{ win = "list", border = "none" },
						},
					},
					command_palette = {
						preview = false,
						layout = {
							backdrop = false,
							box = "vertical",
							border = true,
							title = "{title} {live} {flags}",
							title_pos = "center",
							row = 0.14,
							width = function()
								return math.min(94, math.max(72, math.floor(vim.o.columns * 0.46)))
							end,
							min_width = 68,
							height = function()
								return math.max(12, math.min(18, vim.o.lines - 10))
							end,
							min_height = 10,
							{ win = "input", height = 1, border = "bottom" },
							{ win = "list", border = "none" },
						},
					},
					branches = {
						preview = false,
						layout = {
							backdrop = false,
							box = "vertical",
							border = true,
							title = "{title} {live} {flags}",
							title_pos = "center",
							row = 0.16,
							width = function()
								return math.min(92, math.max(78, math.floor(vim.o.columns * 0.46)))
							end,
							min_width = 74,
							height = function()
								return math.max(9, math.min(15, vim.o.lines - 12))
							end,
							min_height = 8,
							{ win = "input", height = 1, border = "bottom" },
							{ win = "list", border = "none" },
						},
					},
					projects = {
						preview = false,
						layout = {
							backdrop = false,
							box = "vertical",
							border = true,
							title = "{title} {live} {flags}",
							title_pos = "center",
							row = 0.18,
							width = function()
								return math.min(92, math.max(78, math.floor(vim.o.columns * 0.46)))
							end,
							min_width = 74,
							height = function()
								return math.max(8, math.min(14, vim.o.lines - 12))
							end,
							min_height = 8,
							{ win = "input", height = 1, border = "bottom" },
							{ win = "list", border = "none" },
						},
					},
					themes = {
						preview = false,
						layout = {
							backdrop = false,
							box = "vertical",
							border = true,
							title = "{title} {live} {flags}",
							title_pos = "center",
							row = 0.22,
							width = function()
								return math.min(88, math.max(72, math.floor(vim.o.columns * 0.42)))
							end,
							min_width = 68,
							height = function()
								return math.max(7, math.min(10, vim.o.lines - 10))
							end,
							min_height = 7,
							{ win = "input", height = 1, border = "bottom" },
							{ win = "list", border = "none" },
						},
					},
				},
				sources = {
					lsp_references = {
						filter = {
							filter = function(item)
								return not (item.file and item.file:find("_laravel_idea", 1, true))
							end,
						},
					},
					diagnostics = {
						filter = {
							filter = function(item)
								local file = item.file or ""
								local msg = tostring(item.comment or item.text or "")
								return not (
									file:find("_laravel_idea", 1, true)
									or msg:find("_laravel_idea", 1, true)
									or msg:find("LaravelIdea", 1, true)
								)
							end,
						},
					},
					explorer = {
						hidden = true,
						ignored = false,
						exclude = { ".git" },
						layout = {
							preset = "sidebar",
							preview = false,
							layout = {
								width = function()
									return math.min(48, math.max(34, math.floor(vim.o.columns * 0.18)))
								end,
								min_width = 34,
							},
						},
						on_show = function()
							for _, win in ipairs(vim.api.nvim_list_wins()) do
								local ft = vim.bo[vim.api.nvim_win_get_buf(win)].filetype
								if ft == "snacks_picker_list" or ft == "snacks_layout_box" then
									local whl = vim.wo[win].winhighlight
									whl = whl:gsub("SnacksPickerList", "SnacksExplorer"):gsub("SnacksPickerBox", "SnacksExplorer"):gsub("SnacksNormalNC", "SnacksExplorer"):gsub("SnacksNormal", "SnacksExplorer")
									vim.wo[win].winhighlight = whl
								end
							end
						end,
					},
				},
			},
			dashboard = require("mistcode.dashboard").opts(),
			terminal = {
				enabled = true,
			},
			zen = {
				enabled = true,
				center = false,
				toggles = { dim = false },
				show = { statusline = false, tabline = false },
				win = {
					style = "zen",
					width = function()
						return vim.o.columns
					end,
					height = 0,
					border = "none",
					backdrop = false,
				},
			},
		},
	},
}
