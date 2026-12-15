-- Mistcode dashboard layout.
--
-- A compact two-pane launchpad with a brand/workspace card, recent files and
-- quick actions. Everything renders as Mistcode-styled cards inside Snacks' dashboard
-- engine so keybindings, resizing and startup integration keep working.

local M = {}

local W = 42
local INNER = W - 4
local PANE_GAP = 4
local LABEL_WIDTH = 28

local function chunk(text, hl)
	return { text, hl = hl }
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

local function pad_text(text, target, fill)
	text = truncate(text, target)
	local gap = math.max(0, target - display_width(text))
	return text .. string.rep(fill or " ", gap)
end

local function chunks_width(chunks)
	local width = 0
	for _, item in ipairs(chunks) do
		width = width + display_width(item[1])
	end
	return width
end

local function pad_chunks(chunks, target, hl)
	local gap = math.max(0, target - chunks_width(chunks))
	if gap > 0 then
		chunks[#chunks + 1] = chunk(string.rep(" ", gap), hl or "MistDashSurface")
	end
	return chunks
end

local function trim_chunks(chunks, max_width)
	local out = {}
	local used = 0
	for _, item in ipairs(chunks) do
		local w = display_width(item[1])
		if used + w <= max_width then
			out[#out + 1] = item
			used = used + w
		elseif used < max_width then
			local text = truncate(item[1], max_width - used)
			if text ~= "" then
				out[#out + 1] = chunk(text, item.hl)
			end
			break
		else
			break
		end
	end
	return out
end

local function icon_cell(icon, hl)
	local text = truncate(icon or "", 2)
	local gap = math.max(0, 2 - display_width(text))
	return chunk(text .. string.rep(" ", gap), hl or "MistDashIcon")
end

local function card_top(title)
	if not title or title == "" then
		return { text = { chunk("╭" .. string.rep("─", W - 2) .. "╮", "MistDashBorder") } }
	end
	local dashes = math.max(0, W - display_width(title) - 5)
	return {
		text = {
			chunk("╭─ ", "MistDashBorder"),
			chunk(title, "MistDashTitle"),
			chunk(" " .. string.rep("─", dashes) .. "╮", "MistDashBorder"),
		},
	}
end

local function card_bottom()
	return { text = { chunk("╰" .. string.rep("─", W - 2) .. "╯", "MistDashBorder") } }
end

local function card_row(interior)
	local body = trim_chunks(interior, INNER)
	pad_chunks(body, INNER, "MistDashSurface")
	local out = { chunk("│ ", "MistDashBorder") }
	vim.list_extend(out, body)
	out[#out + 1] = chunk(" │", "MistDashBorder")
	return { text = out }
end

local function gap_item(pane)
	return { pane = pane, text = { { " " } } }
end

local function action_interior(icon, label, key)
	local label_text = pad_text(label, LABEL_WIDTH)
	return {
		chunk(" ", "MistDashSurface"),
		icon_cell(icon),
		chunk("  ", "MistDashSurface"),
		chunk(label_text, "MistDashLabel"),
		chunk(" ", "MistDashSurface"),
		chunk(" " .. truncate(key, 1) .. " ", "MistDashKey"),
		chunk(" ", "MistDashSurface"),
	}
end

local function action_item(icon, label, key, action)
	local item = card_row(action_interior(icon, label, key))
	item.action = action
	item.key = key
	return item
end

local function git(args, cwd)
	local cmd = { "git", "-C", cwd }
	vim.list_extend(cmd, args)
	local res = vim.system(cmd, { text = true, env = { GIT_TERMINAL_PROMPT = "0" } }):wait(2500)
	if not res or res.code ~= 0 then
		return nil
	end
	return (res.stdout or ""):gsub("\n+$", "")
end

local function workspace_info()
	local cwd = vim.fn.getcwd()
	local root = git({ "rev-parse", "--show-toplevel" }, cwd)
	local repo = root ~= nil and root ~= ""
	if repo then
		root = vim.fs.normalize(root)
	else
		root = vim.fs.normalize(cwd)
	end

	local info = {
		root = root,
		name = vim.fs.basename(root),
		repo = repo,
		branch = nil,
		upstream = false,
		ahead = 0,
		behind = 0,
		gone = false,
		dirty = 0,
	}
	if info.name == "" then
		info.name = root
	end

	if repo then
		local out = git({ "status", "--porcelain=v1", "-b", "--untracked-files=normal" }, root)
		if out then
			local first = true
			for line in (out .. "\n"):gmatch("(.-)\n") do
				if line ~= "" then
					if first then
						first = false
						if line:sub(1, 3) == "## " then
							local head = line:sub(4)
							local bracket = head:match("%[([^%]]+)%]")
							local clean_head = head:gsub("%s*%[[^%]]+%]$", "")
							local branch, rest = clean_head:match("^(.-)%.%.%.(.+)$")
							if branch then
								info.branch = branch
								info.upstream = true
								if bracket then
									if bracket:find("gone", 1, true) then
										info.gone = true
									end
									info.ahead = tonumber(bracket:match("ahead (%d+)")) or 0
									info.behind = tonumber(bracket:match("behind (%d+)")) or 0
								end
							else
								local b = clean_head:match("^No commits yet on (.+)$") or clean_head
								if b == "HEAD (no branch)" then
									b = "detached HEAD"
								end
								info.branch = b
							end
						end
					else
						info.dirty = info.dirty + 1
					end
				end
			end
		end
	end
	return info
end

local function branch_interior(info)
	local chunks = {
		chunk(" ", "MistDashSurface"),
		icon_cell(""),
		chunk("  ", "MistDashSurface"),
	}
	local available = INNER - 5

	if not info.repo then
		chunks[#chunks + 1] = chunk(truncate("Not a git repository", available), "MistDashMuted")
		return chunks
	end
	if not info.branch then
		chunks[#chunks + 1] = chunk("—", "MistDashMuted")
		return chunks
	end

	local sep = "  ·  "
	local tracking = {}
	if info.gone then
		tracking[#tracking + 1] = chunk("gone", "MistDashError")
	elseif info.upstream then
		if info.ahead == 0 and info.behind == 0 then
			tracking[#tracking + 1] = chunk("✓ synced", "MistDashGreen")
		else
			if info.ahead > 0 then
				tracking[#tracking + 1] = chunk("↑" .. info.ahead, "MistDashBlue")
			end
			if info.ahead > 0 and info.behind > 0 then
				tracking[#tracking + 1] = chunk(" ", "MistDashSurface")
			end
			if info.behind > 0 then
				tracking[#tracking + 1] = chunk("↓" .. info.behind, "MistDashWarning")
			end
		end
	else
		tracking[#tracking + 1] = chunk("local", "MistDashMuted")
	end

	local dirty
	if info.dirty == 0 then
		dirty = chunk("✓ clean", "MistDashGreen")
	else
		dirty = chunk(
			"● " .. info.dirty .. (info.dirty == 1 and " change" or " changes"),
			"MistDashWarning"
		)
	end

	local status_width = chunks_width(tracking) + display_width(sep) + display_width(dirty[1])
	local branch_max = math.max(6, available - status_width - display_width(sep))
	local branch = truncate(info.branch, branch_max)
	chunks[#chunks + 1] = chunk(branch, "MistDashAccent")
	chunks[#chunks + 1] = chunk(sep, "MistDashMuted")
	vim.list_extend(chunks, tracking)
	chunks[#chunks + 1] = chunk(sep, "MistDashMuted")
	chunks[#chunks + 1] = dirty
	return chunks
end

local function hero_card(info, pane)
	local items = {}
	local function add(item)
		item.pane = pane
		items[#items + 1] = item
		return item
	end

	add(card_top(nil))
	add(card_row({
		chunk(" ", "MistDashSurface"),
		chunk("▍", "MistDashAccentBar"),
		chunk("  ", "MistDashSurface"),
		chunk("Mistcode", "MistDashTitle"),
	}))
	add(card_row({
		chunk(" ", "MistDashSurface"),
		chunk("▍", "MistDashAccentBar"),
		chunk("  ", "MistDashSurface"),
		chunk("Neovim workspace", "MistDashMuted"),
	}))
	add(card_row({ chunk(" ", "MistDashSurface") }))
	local project_item = card_row({
		chunk(" ", "MistDashSurface"),
		icon_cell("󰉋"),
		chunk("  ", "MistDashSurface"),
		chunk(pad_text(info.name, LABEL_WIDTH), "MistDashTitle"),
		chunk(" ", "MistDashSurface"),
		chunk(" p ", "MistDashKey"),
		chunk(" ", "MistDashSurface"),
	})
	project_item.key = "p"
	project_item.action = function(self)
		require("mistcode.projects").select({
			on_change = function()
				if
					self
					and self.buf
					and vim.api.nvim_buf_is_valid(self.buf)
					and self.win
					and vim.api.nvim_win_is_valid(self.win)
				then
					self:update()
				else
					require("snacks").dashboard()
				end
			end,
		})
	end
	add(project_item)
	add(card_row(branch_interior(info)))
	add(card_bottom())
	return items
end

local function file_label_chunks(file, root, max_width)
	local rel = file
	local normalized_root = vim.fs.normalize(root):gsub("/$", "")
	local normalized_file = vim.fs.normalize(file)
	if normalized_file:sub(1, #normalized_root + 1) == normalized_root .. "/" then
		rel = normalized_file:sub(#normalized_root + 2)
	else
		rel = vim.fn.fnamemodify(file, ":~")
	end
	local dir = vim.fs.dirname(rel)
	local name = vim.fs.basename(rel)
	if not dir or dir == "." then
		dir = ""
	end

	if dir == "" or display_width(name) > max_width - 8 then
		return { chunk(pad_text(name, max_width), "MistDashLabel") }
	end
	local remaining = max_width - display_width(name) - 1
	local dir_text = truncate(dir, remaining)
	local used = display_width(name) + 1 + display_width(dir_text)
	return {
		chunk(name, "MistDashLabel"),
		chunk(" " .. dir_text .. string.rep(" ", math.max(0, max_width - used)), "MistDashMuted"),
	}
end

local function recent_row(file, root, key)
	local interior = {
		chunk(" ", "MistDashSurface"),
		icon_cell("󰈔"),
		chunk("  ", "MistDashSurface"),
	}
	vim.list_extend(interior, file_label_chunks(file, root, LABEL_WIDTH))
	interior[#interior + 1] = chunk(" ", "MistDashSurface")
	interior[#interior + 1] = chunk(" " .. key .. " ", "MistDashKey")
	interior[#interior + 1] = chunk(" ", "MistDashSurface")
	local item = card_row(interior)
	item.action = ":e " .. vim.fn.fnameescape(file)
	item.key = key
	return item
end

local function recent_card(info, pane)
	local items = {}
	local function add(item)
		item.pane = pane
		items[#items + 1] = item
		return item
	end

	add(card_top("Recent files"))
	local files = {}
	local ok, found = pcall(function()
		local out = {}
		for file in require("snacks").dashboard.oldfiles({ filter = { [info.root] = true } }) do
			out[#out + 1] = file
			if #out >= 5 then
				break
			end
		end
		return out
	end)
	if ok and found then
		files = found
	end

	if #files == 0 then
		add(card_row({
			chunk(" ", "MistDashSurface"),
			icon_cell("󰅇"),
			chunk("  ", "MistDashSurface"),
			chunk(truncate("No recent files in this project", INNER - 5), "MistDashMuted"),
		}))
	else
		for i, file in ipairs(files) do
			add(recent_row(file, info.root, tostring(i)))
		end
	end
	for _ = #files + 1, 5 do
		add(card_row({ chunk(" ", "MistDashSurface") }))
	end
	add(card_bottom())
	return items
end

local function startup_item(pane)
	local chunks = {
		chunk("  ", "MistDashFooter"),
		chunk("󰓅  ", "MistDashFooterAccent"),
	}
	local ok, stats = pcall(function()
		return require("lazy.stats").stats()
	end)
	if ok and stats then
		chunks[#chunks + 1] = chunk(
			string.format("%d/%d plugins loaded", stats.loaded or 0, stats.count or 0),
			"MistDashFooter"
		)
		if stats.startuptime and stats.startuptime > 0 then
			local ms = math.floor(stats.startuptime * 100 + 0.5) / 100
			chunks[#chunks + 1] = chunk("  ·  ", "MistDashFooter")
			chunks[#chunks + 1] = chunk(string.format("%sms", ms), "MistDashFooterAccent")
		end
	else
		chunks[#chunks + 1] = chunk("Neovim workspace", "MistDashFooter")
	end
	return { pane = pane, text = chunks }
end

local FILES_ACTIONS = {
	{ "󰈞", "Find files", "f", ":lua Snacks.picker.files()" },
	{ "󰱼", "Find text", "g", ":lua Snacks.picker.grep()" },
	{ "󰉋", "Explorer", "e", ":lua Snacks.explorer()" },
	{ "󰅇", "Recent files", "r", ":lua Snacks.picker.recent()" },
	{ "󰈭", "New file", "n", ":ene | startinsert" },
}

local TOOLS_ACTIONS = {
	{ "󰍉", "Command palette", "a", ":lua require('mistcode.command_palette').open()" },
	{ "", "Switch branch", "b", ":lua require('mistcode.branches').select()" },
	{ "󰆍", "Terminal", "t", ":lua Snacks.terminal()" },
	{ "󰒲", "Lazy", "l", ":Lazy" },
	{ "󰐥", "Quit", "Q", ":qa" },
}

local function actions_card(title, actions, pane)
	local items = {}
	local function add(item)
		item.pane = pane
		items[#items + 1] = item
		return item
	end
	add(card_top(title))
	for _, action in ipairs(actions) do
		add(action_item(action[1], action[2], action[3], action[4]))
	end
	add(card_bottom())
	return items
end

function M.opts()
	return {
		enabled = true,
		width = W,
		pane_gap = PANE_GAP,
		sections = function()
			local info = workspace_info()
			local items = {}
			vim.list_extend(items, hero_card(info, 1))
			items[#items + 1] = gap_item(1)
			vim.list_extend(items, recent_card(info, 1))
			items[#items + 1] = gap_item(1)
			items[#items + 1] = startup_item(1)

			vim.list_extend(items, actions_card("Files", FILES_ACTIONS, 2))
			items[#items + 1] = gap_item(2)
			vim.list_extend(items, actions_card("Tools", TOOLS_ACTIONS, 2))
			return items
		end,
	}
end

return M
