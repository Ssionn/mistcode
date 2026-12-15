-- Mistcode themes.
--
-- Mistcode is the default and uses the original T3 Code-derived palette in
-- palette.lua. The additional themes provide complete role/syntax/ANSI
-- palettes so every Mistcode-specific highlight (dashboard, command palette,
-- OpenCode page, branch/project selectors, ...) follows the chosen theme.

local palette = require("mistcode.palette")

local M = {}

local function mix(fg, bg, alpha)
	return palette.mix(fg, bg, alpha)
end

M.mix = mix

local function toward(color, target, amount)
	return mix(target, color, amount)
end

local function build_roles(spec, light)
	local canvas = spec.bg
	local surface = spec.surface
	local fg = spec.fg
	local muted = spec.muted
	local accent = spec.accent
	local accent_fg = spec.accentForeground or canvas
	local accent_text = spec.accentText or accent
	local red = spec.red
	local yellow = spec.yellow
	local error_fg = toward(red, light and "#000000" or "#ffffff", light and 0.30 or 0.18)
	local warning_fg = toward(yellow, light and "#000000" or "#ffffff", light and 0.35 or 0.22)

	return {
		canvas = canvas,
		chrome = canvas,
		toolbar = canvas,
		toolbarForeground = fg,
		toolbarBorder = spec.border,
		toolbarControl = surface,
		toolbarControlForeground = fg,
		toolbarControlHover = mix(fg, surface, light and 0.06 or 0.10),
		surface = surface,
		surfaceRaised = surface,
		surfaceOverlay = surface,
		text = fg,
		textMuted = muted,
		border = spec.border,
		input = mix(fg, surface, light and 0.14 or 0.16),
		focus = accent,
		accent = accent,
		accentForeground = accent_fg,
		secondary = surface,
		secondaryForeground = fg,
		muted = surface,
		mutedForeground = muted,
		placeholder = muted,
		secondaryLabel = muted,
		iconMuted = muted,
		error = red,
		errorForeground = error_fg,
		errorSurface = mix(red, canvas, light and 0.12 or 0.16),
		warning = yellow,
		warningForeground = warning_fg,
		warningSurface = mix(yellow, canvas, light and 0.12 or 0.16),
		update = accent,
		updateForeground = accent_text,
		updateSurface = mix(accent, canvas, light and 0.10 or 0.16),
		accentSurface = mix(fg, surface, light and 0.05 or 0.08),
		accentSurfaceForeground = fg,
		messageSurface = mix(fg, surface, light and 0.04 or 0.06),
		messageForeground = fg,
		messageAction = accent,
		messageActionForeground = accent_fg,
		messageActionHover = accent,
		codeBackground = surface,
		codeForeground = fg,
		searchMatchBackground = mix(yellow, canvas, light and 0.24 or 0.34),
		searchMatchForeground = fg,
		searchMatchActiveBackground = yellow,
		searchMatchActiveForeground = canvas,
		sidebar = canvas,
		sidebarForeground = fg,
		sidebarMutedForeground = muted,
		sidebarControlSurface = surface,
		sidebarRowHover = mix(fg, canvas, light and 0.04 or 0.06),
		sidebarRowActive = mix(accent, canvas, light and 0.10 or 0.14),
		sidebarRowSelected = surface,
		sidebarBorder = spec.border,
		terminalBackground = canvas,
		terminalForeground = fg,
		terminalCursor = accent_text,
		terminalSelection = spec.selection or mix(accent, canvas, light and 0.18 or 0.28),
		terminalScrollbar = mix(fg, surface, light and 0.12 or 0.14),
		terminalScrollbarHover = mix(fg, surface, light and 0.24 or 0.28),
	}
end

local function build_syntax(spec)
	local syntax = {
		comment = spec.comment or spec.muted,
		string = spec.green,
		number = spec.cyan or spec.blue,
		constant = spec.yellow,
		keyword = spec.pink or spec.purple,
		variable = spec.orange or spec.yellow,
		parameter = spec.muted,
		["function"] = spec.purple or spec.blue,
		type = spec.yellow or spec.cyan,
		namespace = spec.orange or spec.yellow,
		operator = spec.cyan or spec.blue,
		punctuation = spec.punctuation or spec.muted,
		regexp = spec.cyan or spec.green,
		escape = spec.cyan or spec.green,
		tag = spec.red,
		attribute = spec.green,
		decorator = spec.blue,
		magic = spec.pink or spec.purple,
		invalid = spec.fg,
	}
	for key, value in pairs(spec.syntax or {}) do
		syntax[key] = value
	end
	return syntax
end

local function build_ansi(spec, light)
	local black = light and "#1f1f21" or mix(spec.fg, "#000000", 0.08)
	local white = light and spec.muted or spec.fg
	local bright_black = light and "#3a3a3d" or spec.muted
	return {
		black,
		spec.red,
		spec.green,
		spec.yellow,
		spec.blue,
		spec.purple,
		spec.cyan,
		white,
		bright_black,
		spec.red,
		spec.green,
		spec.yellow,
		spec.blue,
		spec.purple,
		spec.cyan,
		spec.fg,
	}
end

local definitions = {
	{
		id = "mistcode",
		name = "Mistcode",
		description = "Default · mist-inspired T3 palette",
		swatches = {
			palette.roles.dark.updateForeground,
			palette.syntax.dark.string,
			palette.syntax.dark.number,
			palette.roles.dark.error,
			palette.syntax.dark["function"],
		},
	},
	{
		id = "tokyonight",
		name = "Tokyo Night",
		description = "Deep blue night with neon accents",
		dark = {
			bg = "#1a1b26",
			surface = "#1f2335",
			border = "#2f334d",
			fg = "#c0caf5",
			muted = "#7982a9",
			accent = "#7aa2f7",
			accentForeground = "#1a1b26",
			accentText = "#7aa2f7",
			green = "#9ece6a",
			red = "#f7768e",
			yellow = "#e0af68",
			orange = "#ff9e64",
			blue = "#7aa2f7",
			cyan = "#7dcfff",
			purple = "#bb9af7",
			pink = "#bb9af7",
			comment = "#565f89",
			punctuation = "#9aa5ce",
			syntax = {
				["function"] = "#7aa2f7",
				type = "#7dcfff",
				number = "#ff9e64",
				keyword = "#bb9af7",
			},
		},
		light = {
			bg = "#e1e2e7",
			surface = "#f2f3f7",
			border = "#c4c8da",
			fg = "#343b58",
			muted = "#6c6e82",
			accent = "#2e7de9",
			accentForeground = "#ffffff",
			accentText = "#2e7de9",
			green = "#587539",
			red = "#f52a65",
			yellow = "#8c6c3e",
			orange = "#b15c00",
			blue = "#2e7de9",
			cyan = "#007197",
			purple = "#7847bd",
			pink = "#9854f1",
			comment = "#848cb5",
			punctuation = "#6c6e82",
			syntax = {
				["function"] = "#2e7de9",
				type = "#007197",
				number = "#b15c00",
				keyword = "#9854f1",
			},
		},
	},
	{
		id = "catppuccin",
		name = "Catppuccin",
		description = "Soft pastel Mocha and Latte",
		dark = {
			bg = "#1e1e2e",
			surface = "#24273a",
			border = "#363a4f",
			fg = "#cdd6f4",
			muted = "#7f849c",
			accent = "#89b4fa",
			accentForeground = "#1e1e2e",
			accentText = "#89b4fa",
			green = "#a6e3a1",
			red = "#f38ba8",
			yellow = "#f9e2af",
			orange = "#fab387",
			blue = "#89b4fa",
			cyan = "#94e2d5",
			purple = "#cba6f7",
			pink = "#f5c2e7",
			comment = "#6c7086",
			punctuation = "#9399b2",
			syntax = {
				["function"] = "#89b4fa",
				type = "#f9e2af",
				keyword = "#cba6f7",
				number = "#fab387",
				constant = "#f9e2af",
			},
		},
		light = {
			bg = "#eff1f5",
			surface = "#ffffff",
			border = "#ccd0da",
			fg = "#4c4f69",
			muted = "#6c6f85",
			accent = "#1e66f5",
			accentForeground = "#ffffff",
			accentText = "#1e66f5",
			green = "#40a02b",
			red = "#d20f39",
			yellow = "#df8e1d",
			orange = "#fe640b",
			blue = "#1e66f5",
			cyan = "#179299",
			purple = "#8839ef",
			pink = "#ea76cb",
			comment = "#9ca0b0",
			punctuation = "#7c7f93",
			syntax = {
				["function"] = "#1e66f5",
				type = "#df8e1d",
				keyword = "#8839ef",
				number = "#fe640b",
				constant = "#df8e1d",
			},
		},
	},
	{
		id = "nord",
		name = "Nord",
		description = "Arctic blue-grey and frost",
		dark = {
			bg = "#2e3440",
			surface = "#3b4252",
			border = "#434c5e",
			fg = "#eceff4",
			muted = "#9aa5b8",
			accent = "#88c0d0",
			accentForeground = "#2e3440",
			accentText = "#88c0d0",
			green = "#a3be8c",
			red = "#bf616a",
			yellow = "#ebcb8b",
			orange = "#d08770",
			blue = "#81a1c1",
			cyan = "#88c0d0",
			purple = "#b48ead",
			pink = "#b48ead",
			comment = "#616e88",
			punctuation = "#81a1c1",
			syntax = {
				["function"] = "#88c0d0",
				type = "#8fbcbb",
				keyword = "#81a1c1",
				number = "#b48ead",
				constant = "#ebcb8b",
				operator = "#81a1c1",
			},
		},
		light = {
			bg = "#eceff4",
			surface = "#ffffff",
			border = "#d8dee9",
			fg = "#2e3440",
			muted = "#6e7a8e",
			accent = "#5e81ac",
			accentForeground = "#ffffff",
			accentText = "#5e81ac",
			green = "#5e8a52",
			red = "#bf616a",
			yellow = "#b48a3c",
			orange = "#bf7a56",
			blue = "#5e81ac",
			cyan = "#3b8a99",
			purple = "#8a6fa8",
			pink = "#a56eab",
			comment = "#7b88a1",
			punctuation = "#7b88a1",
			syntax = {
				["function"] = "#5e81ac",
				type = "#3b8a99",
				keyword = "#8a6fa8",
				number = "#b48a3c",
				constant = "#b48a3c",
			},
		},
	},
	{
		id = "gruvbox",
		name = "Gruvbox",
		description = "Warm retro earth tones",
		dark = {
			bg = "#282828",
			surface = "#32302f",
			border = "#504945",
			fg = "#ebdbb2",
			muted = "#a89984",
			accent = "#fabd2f",
			accentForeground = "#282828",
			accentText = "#fabd2f",
			green = "#b8bb26",
			red = "#fb4934",
			yellow = "#fabd2f",
			orange = "#fe8019",
			blue = "#83a598",
			cyan = "#8ec07c",
			purple = "#d3869b",
			pink = "#d3869b",
			comment = "#928374",
			punctuation = "#a89984",
			syntax = {
				["function"] = "#8ec07c",
				type = "#fabd2f",
				keyword = "#fb4934",
				number = "#d3869b",
				constant = "#fe8019",
				variable = "#83a598",
				operator = "#fe8019",
			},
		},
		light = {
			bg = "#fbf1c7",
			surface = "#f2e5bc",
			border = "#d5c4a1",
			fg = "#3c3836",
			muted = "#7c6f64",
			accent = "#af3a03",
			accentForeground = "#ffffff",
			accentText = "#af3a03",
			green = "#79740e",
			red = "#9d0006",
			yellow = "#b57614",
			orange = "#d65d0e",
			blue = "#076678",
			cyan = "#427b58",
			purple = "#8f3f71",
			pink = "#b16286",
			comment = "#928374",
			punctuation = "#7c6f64",
			syntax = {
				["function"] = "#427b58",
				type = "#b57614",
				keyword = "#9d0006",
				number = "#8f3f71",
				constant = "#d65d0e",
				variable = "#076678",
				operator = "#d65d0e",
			},
		},
	},
	{
		id = "rosepine",
		name = "Rosé Pine",
		description = "Muted rose, gold and lavender",
		dark = {
			bg = "#191724",
			surface = "#1f1d2e",
			border = "#26233a",
			fg = "#e0def4",
			muted = "#908caa",
			accent = "#c4a7e7",
			accentForeground = "#191724",
			accentText = "#c4a7e7",
			green = "#9ccfd8",
			red = "#eb6f92",
			yellow = "#f6c177",
			orange = "#ebbcba",
			blue = "#9ccfd8",
			cyan = "#9ccfd8",
			purple = "#c4a7e7",
			pink = "#eb6f92",
			comment = "#6e6a86",
			punctuation = "#908caa",
			syntax = {
				string = "#f6c177",
				keyword = "#c4a7e7",
				["function"] = "#ebbcba",
				type = "#9ccfd8",
				number = "#ebbcba",
				constant = "#ebbcba",
				variable = "#9ccfd8",
			},
		},
		light = {
			bg = "#faf4ed",
			surface = "#fffaf3",
			border = "#dfdad9",
			fg = "#575279",
			muted = "#797593",
			accent = "#907aa9",
			accentForeground = "#fffaf3",
			accentText = "#907aa9",
			green = "#56949f",
			red = "#b4637a",
			yellow = "#ea9d34",
			orange = "#d7827e",
			blue = "#286983",
			cyan = "#56949f",
			purple = "#907aa9",
			pink = "#b4637a",
			comment = "#9893a5",
			punctuation = "#9893a5",
			syntax = {
				string = "#ea9d34",
				keyword = "#907aa9",
				["function"] = "#286983",
				type = "#56949f",
				number = "#d7827e",
				constant = "#ea9d34",
				variable = "#d7827e",
			},
		},
	},
}

local by_id = {}
for _, def in ipairs(definitions) do
	by_id[def.id] = def
	if not def.swatches and def.dark then
		def.swatches = {
			def.dark.accent,
			def.dark.green,
			def.dark.yellow,
			def.dark.red,
			def.dark.purple,
		}
	end
end

local selected
local built = {}

local function state_file()
	return vim.fn.stdpath("state") .. "/mistcode_theme.json"
end

local function load_selected()
	if selected then
		return selected
	end
	selected = "mistcode"
	local file = io.open(state_file(), "r")
	if file then
		local content = file:read("*a")
		file:close()
		local ok, decoded = pcall(vim.json.decode, content or "")
		if ok then
			local id = type(decoded) == "table" and decoded.theme or (type(decoded) == "string" and decoded)
			if type(id) == "string" and by_id[id] then
				selected = id
			end
		end
	end
	return selected
end

local function save_selected(id)
	local file = io.open(state_file(), "w")
	if file then
		file:write(vim.json.encode({ theme = id }))
		file:close()
	end
end

local function resolve_id(name)
	if type(name) ~= "string" then
		return nil
	end
	local wanted = name:lower():gsub("%s+", "")
	if by_id[wanted] then
		return wanted
	end
	for _, def in ipairs(definitions) do
		if def.name:lower():gsub("%s+", "") == wanted then
			return def.id
		end
	end
end

function M.list()
	local out = {}
	for _, def in ipairs(definitions) do
		out[#out + 1] = {
			id = def.id,
			name = def.name,
			description = def.description,
			swatches = def.swatches,
		}
	end
	return out
end

function M.current()
	return load_selected()
end

function M.current_name()
	local def = by_id[load_selected()]
	return def and def.name or "Mistcode"
end

function M.get()
	local id = load_selected()
	local def = by_id[id] or by_id.mistcode
	local appearance = vim.o.background == "light" and "light" or "dark"
	if def.id == "mistcode" then
		return {
			id = def.id,
			name = def.name,
			appearance = appearance,
			r = palette.roles[appearance],
			s = palette.syntax[appearance],
			ansi = palette.ansi[appearance],
		}
	end
	local cache_key = def.id .. ":" .. appearance
	local cached = built[cache_key]
	if cached then
		return cached
	end
	local spec = def[appearance] or def.dark
	local light = appearance == "light"
	local data = {
		id = def.id,
		name = def.name,
		appearance = appearance,
		r = build_roles(spec, light),
		s = build_syntax(spec),
		ansi = build_ansi(spec, light),
	}
	built[cache_key] = data
	return data
end

function M.set(name, opts)
	opts = opts or {}
	local id = resolve_id(name)
	if not id then
		vim.notify("Unknown theme: " .. tostring(name), vim.log.levels.WARN)
		return false
	end
	selected = id
	save_selected(id)
	if vim.g.colors_name == "mistcode" then
		pcall(vim.cmd.colorscheme, "mistcode")
	end
	if not opts.silent then
		vim.notify("Mistcode theme: " .. by_id[id].name, vim.log.levels.INFO)
	end
	pcall(vim.cmd, "redrawstatus")
	vim.api.nvim_exec_autocmds("User", { pattern = "MistcodeThemeChanged", data = { theme = id } })
	return true
end

local function display_width(text)
	return vim.fn.strdisplaywidth(text or "")
end

local function truncate(text, max_width)
	text = tostring(text or "")
	if max_width <= 0 then
		return ""
	end
	if display_width(text) <= max_width then
		return text
	end
	local out, used = {}, 0
	for _, char in ipairs(vim.fn.split(text, "\\zs")) do
		local w = display_width(char)
		if used + w > max_width - 1 then
			break
		end
		out[#out + 1] = char
		used = used + w
	end
	return table.concat(out) .. "…"
end

local function align(text, width)
	text = truncate(text, width)
	return text .. string.rep(" ", math.max(0, width - display_width(text)))
end

local function format_item(item)
	local chunks = {
		{ align(item.current and "●" or "󰔎", 2) .. " ", item.current and "BranchSelectorIconCurrent" or "BranchSelectorIconLocal" },
		{ align(item.label or item.name or "", 15), item.current and "BranchSelectorCurrentName" or "BranchSelectorBranch" },
		{ "  " },
		{ align(item.desc or item.description or "", 39), "BranchSelectorSubject" },
		{ "  " },
	}
	for i = 1, #(item.swatches or {}) do
		chunks[#chunks + 1] = {
			"■ ",
			string.format("MistcodeSwatch_%s_%d", item.id, i),
		}
	end
	return chunks
end

function M.select()
	local current = load_selected()
	local items = {}
	for _, entry in ipairs(M.list()) do
		items[#items + 1] = {
			text = entry.name .. " " .. entry.id .. " " .. entry.description .. " theme colorscheme",
			label = entry.name,
			desc = entry.description,
			id = entry.id,
			swatches = entry.swatches,
			current = entry.id == current,
		}
	end
	return require("snacks").picker.pick({
		title = "Mistcode · Themes",
		prompt = "󰔎 ",
		items = items,
		layout = { preset = "themes" },
		matcher = { sort_empty = false },
		format = format_item,
		confirm = function(picker, item)
			picker:close()
			if item then
				vim.schedule(function()
					M.set(item.id)
				end)
			end
		end,
	})
end

function M.setup()
	vim.api.nvim_create_user_command("Theme", function(opts)
		if opts.args and vim.trim(opts.args) ~= "" then
			M.set(vim.trim(opts.args))
		else
			M.select()
		end
	end, {
		desc = "Select Mistcode theme",
		nargs = "?",
		force = true,
		complete = function(arg_lead)
			local lead = (arg_lead or ""):lower()
			local matches = {}
			for _, entry in ipairs(M.list()) do
				if entry.id:find(lead, 1, true) == 1 or entry.name:lower():find(lead, 1, true) == 1 then
					matches[#matches + 1] = entry.id
				end
			end
			return matches
		end,
	})
end

M._definitions = definitions
M._resolve_id = resolve_id

return M
