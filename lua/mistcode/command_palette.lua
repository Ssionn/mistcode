-- Mistcode command palette.
--
-- A single action palette combining OpenCode actions with general editor,
-- navigation, git, theme and workspace commands.

local M = {}

local function toggle_appearance()
	vim.o.background = vim.o.background == "dark" and "light" or "dark"
	vim.notify("Mistcode " .. vim.o.background .. " mode", vim.log.levels.INFO)
end

local GENERAL_ACTIONS = {
	{
		label = "Find files",
		desc = "Search files in the current project",
		icon = "󰈞",
		keywords = "file open project search banner",
		run = function()
			require("snacks").picker.files()
		end,
	},
	{
		label = "Find text",
		desc = "Live grep across the project",
		icon = "󰱼",
		keywords = "grep search text live find ripgrep",
		run = function()
			require("snacks").picker.grep()
		end,
	},
	{
		label = "Recent files",
		desc = "Open a recently used file",
		icon = "󰅇",
		keywords = "recent oldfiles history",
		run = function()
			require("snacks").picker.recent()
		end,
	},
	{
		label = "Buffers",
		desc = "Switch between open buffers",
		icon = "󰓩",
		keywords = "buffer buffers file tabs",
		run = function()
			require("snacks").picker.buffers()
		end,
	},
	{
		label = "Explorer",
		desc = "Toggle the file tree",
		icon = "󰉋",
		keywords = "explorer file tree sidebar",
		run = function()
			require("snacks").explorer()
		end,
	},
	{
		label = "New file",
		desc = "Create an empty buffer",
		icon = "󰈭",
		keywords = "new file buffer create",
		run = function()
			vim.cmd("ene | startinsert")
		end,
	},
	{
		label = "Switch project",
		desc = "Change the active workspace project",
		icon = "󰉖",
		keywords = "project workspace folder directory change switch",
		run = function()
			require("mistcode.projects").select()
		end,
	},
	{
		label = "Switch branch",
		desc = "Checkout, create or delete git branches",
		icon = "",
		keywords = "git branch checkout switch create",
		run = function()
			require("mistcode.branches").select()
		end,
	},
	{
		label = "Git status",
		desc = "Review changed files",
		icon = "󰊢",
		keywords = "git status changes diff modified",
		run = function()
			require("snacks").picker.git_status()
		end,
	},
	{
		label = "Git log",
		desc = "Browse commits and branches",
		icon = "󰜘",
		keywords = "git log commit history",
		run = function()
			require("snacks").picker.git_log()
		end,
	},
	{
		label = "Terminal",
		desc = "Toggle the terminal",
		icon = "󰆍",
		keywords = "terminal shell console",
		run = function()
			require("snacks").terminal()
		end,
	},
	{
		label = "Diagnostics",
		desc = "Search errors and warnings",
		icon = "󰅚",
		keywords = "diagnostics errors warnings problems lsp",
		run = function()
			require("snacks").picker.diagnostics()
		end,
	},
	{
		label = "Document symbols",
		desc = "Jump to symbols in the current file",
		icon = "󰘦",
		keywords = "symbols outline lsp functions classes",
		run = function()
			require("snacks").picker.lsp_symbols()
		end,
	},
	{
		label = "Keymaps",
		desc = "Search configured keymaps",
		icon = "󰌌",
		keywords = "keymaps keys shortcuts bindings",
		run = function()
			require("snacks").picker.keymaps()
		end,
	},
	{
		label = "Help",
		desc = "Search Neovim help",
		icon = "󰋖",
		keywords = "help docs documentation manual",
		run = function()
			require("snacks").picker.help()
		end,
	},
	{
		label = "Laravel Blade docs",
		desc = "Browse the complete Laravel Blade documentation",
		icon = "󰈙",
		keywords = "laravel blade docs documentation reference templates components directives snippets",
		run = function()
			require("mistcode.blade").docs()
		end,
	},
	{
		label = "Blade variable origins",
		desc = "Show where variables in the current Blade template come from",
		icon = "$",
		keywords = "blade laravel variables origin where from controller view data props include",
		run = function()
			require("mistcode.blade_vars").inspect()
		end,
	},
	{
		label = "Toggle markdown view",
		desc = "Render the current Markdown buffer as a viewer",
		icon = "󰍹",
		keywords = "markdown view viewer preview render rendered docs readme",
		run = function()
			require("mistcode.markdown").toggle()
		end,
	},
	{
		label = "Change theme",
		desc = "Choose a colorscheme: Mistcode, Tokyo Night, Catppuccin, Nord, Gruvbox, Rosé Pine",
		icon = "󰏘",
		keywords = "theme colorscheme appearance picker switch palette mistcode tokyo night catppuccin nord gruvbox rose pine",
		run = function()
			require("mistcode.themes").select()
		end,
	},
	{
		label = "Toggle appearance",
		desc = "Switch between dark and light mode",
		icon = "󰔎",
		keywords = "theme colorscheme dark light background appearance mistcode",
		run = toggle_appearance,
	},
	{
		label = "Toggle zen mode",
		desc = "Hide editor chrome for focus",
		icon = "󰆾",
		keywords = "zen focus distraction free",
		run = function()
			require("snacks").zen()
		end,
	},
	{
		label = "Format buffer",
		desc = "Format the current buffer",
		icon = "󰉿",
		keywords = "format prettier conform code",
		run = function()
			require("conform").format({ async = true, lsp_format = "fallback" })
		end,
	},
	{
		label = "Toggle inline blame",
		desc = "Show or hide inline git blame",
		icon = "󰊇",
		keywords = "git blame inline annotate",
		run = function()
			require("inline_blame").toggle()
		end,
	},
	{
		label = "Open config",
		desc = "Edit Neovim init.lua",
		icon = "󰒓",
		keywords = "config nvim dotfiles init lua settings",
		run = function()
			vim.cmd("edit " .. vim.fn.fnameescape(vim.fn.stdpath("config") .. "/init.lua"))
		end,
	},
	{
		label = "Lazy",
		desc = "Open the plugin manager",
		icon = "󰒲",
		keywords = "lazy plugins update manager",
		run = function()
			vim.cmd("Lazy")
		end,
	},
	{
		label = "Quit Neovim",
		desc = "Close the editor",
		icon = "󰐥",
		keywords = "quit exit close qa",
		run = function()
			vim.cmd("qa")
		end,
	},
}

local function format_item(item)
	return {
		{ item.icon .. "  ", "OpenCodePaletteIcon" },
		{ item.label, "OpenCodePaletteLabel" },
		{ "  " .. (item.desc or ""), "OpenCodePaletteDesc" },
	}
end

function M.items()
	local items = {}
	local ok, opencode = pcall(require, "mistcode.opencode")
	if ok and type(opencode.palette_items) == "function" then
		for _, item in ipairs(opencode.palette_items()) do
			items[#items + 1] = {
				icon = item.icon,
				label = item.label,
				desc = item.desc,
				text = table.concat({
					"opencode",
					item.text or "",
					item.label or "",
					item.desc or "",
				}, " "),
				opencode_action = item.action,
			}
		end
	end
	for _, def in ipairs(GENERAL_ACTIONS) do
		items[#items + 1] = {
			icon = def.icon,
			label = def.label,
			desc = def.desc,
			text = table.concat({
				"action command palette",
				def.label or "",
				def.desc or "",
				def.keywords or "",
			}, " "),
			run = def.run,
		}
	end
	return items
end

function M.open()
	return require("snacks").picker.pick({
		title = "Mistcode · Command palette",
		prompt = "󰍉 ",
		items = M.items(),
		layout = { preset = "command_palette" },
		matcher = { sort_empty = false },
		sort = { fields = { "score:desc", "idx" } },
		format = format_item,
		confirm = function(picker, item)
			picker:close()
			if not item then
				return
			end
			vim.schedule(function()
				if item.opencode_action then
					require("mistcode.opencode").dispatch_action(item.opencode_action)
				elseif item.run then
					item.run()
				end
			end)
		end,
	})
end

M._actions = GENERAL_ACTIONS

return M
