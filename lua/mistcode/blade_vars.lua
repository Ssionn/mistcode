-- Blade variable origin inspector.
--
-- Lists variables used in the current Blade template and traces where they come
-- from: local loop/@props/@php/closure definitions, shared Laravel variables
-- ($errors, $loop, $slot, $attributes, ...), view data passed from controllers,
-- Route::view / response()->view / Mail view calls, View::share, @include data
-- arrays, and component attributes. Runtime-only sources (view composers,
-- arbitrary extract()/dynamic data) are reported as unresolved.

local M = {}

local function trim(text)
	return (tostring(text or ""):gsub("^%s+", ""):gsub("%s+$", ""))
end

local function read_file(path)
	local ok, lines = pcall(vim.fn.readfile, path)
	if ok and type(lines) == "table" then
		return lines, table.concat(lines, "\n")
	end
end

local function find_root()
	local name = vim.api.nvim_buf_get_name(0)
	local start = name ~= "" and vim.fs.dirname(name) or vim.fn.getcwd()
	local root = vim.fs.root(start, { "artisan", "composer.json", ".git" })
	if root then
		return vim.fs.normalize(root)
	end
end

local function relative(root, path)
	path = vim.fs.normalize(path)
	local prefix = vim.fs.normalize(root):gsub("/$", "") .. "/"
	if path:sub(1, #prefix) == prefix then
		return path:sub(#prefix + 1)
	end
	return path
end

local function view_name_for(file, root)
	local normalized = vim.fs.normalize(file)
	local prefix = vim.fs.normalize(root .. "/resources/views") .. "/"
	if normalized:sub(1, #prefix) ~= prefix then
		return nil
	end
	local rel = normalized:sub(#prefix + 1)
	rel = rel:gsub("%.blade%.php$", ""):gsub("%.php$", "")
	return rel:gsub("/", ".")
end

local function component_name_for(file, root)
	local normalized = vim.fs.normalize(file)
	local prefix = vim.fs.normalize(root .. "/resources/views/components") .. "/"
	if normalized:sub(1, #prefix) ~= prefix then
		return nil
	end
	local rel = normalized:sub(#prefix + 1):gsub("%.blade%.php$", "")
	return rel:gsub("/", ".")
end

-- Text helpers ----------------------------------------------------------------

local function find_matching(text, pos, open_char, close_char)
	local depth = 0
	local quote = nil
	local i = pos
	while i <= #text do
		local ch = text:sub(i, i)
		if quote then
			if ch == "\\" then
				i = i + 1
			elseif ch == quote then
				quote = nil
			end
		elseif ch == "'" or ch == '"' then
			quote = ch
		elseif ch == open_char then
			depth = depth + 1
		elseif ch == close_char then
			depth = depth - 1
			if depth == 0 then
				return i
			end
		end
		i = i + 1
	end
	return nil
end

local function split_top_level(text)
	local parts = {}
	local start = 1
	local depth = 0
	local quote = nil
	local i = 1
	while i <= #text do
		local ch = text:sub(i, i)
		if quote then
			if ch == "\\" then
				i = i + 1
			elseif ch == quote then
				quote = nil
			end
		elseif ch == "'" or ch == '"' then
			quote = ch
		elseif ch == "(" or ch == "[" or ch == "{" then
			depth = depth + 1
		elseif ch == ")" or ch == "]" or ch == "}" then
			depth = math.max(0, depth - 1)
		elseif ch == "," and depth == 0 then
			parts[#parts + 1] = trim(text:sub(start, i - 1))
			start = i + 1
		end
		i = i + 1
	end
	local last = trim(text:sub(start))
	if last ~= "" or #parts == 0 then
		parts[#parts + 1] = last
	end
	return parts
end

local function find_top_level_arrow(text)
	local depth = 0
	local quote = nil
	local i = 1
	while i <= #text - 1 do
		local ch = text:sub(i, i)
		if quote then
			if ch == "\\" then
				i = i + 1
			elseif ch == quote then
				quote = nil
			end
		elseif ch == "'" or ch == '"' then
			quote = ch
		elseif ch == "(" or ch == "[" or ch == "{" then
			depth = depth + 1
		elseif ch == ")" or ch == "]" or ch == "}" then
			depth = math.max(0, depth - 1)
		elseif depth == 0 and ch == "=" and text:sub(i + 1, i + 1) == ">" then
			return i
		end
		i = i + 1
	end
end

local function strip_quotes(text)
	text = trim(text)
	local quote = text:sub(1, 1)
	if (quote == "'" or quote == '"') and text:sub(-1) == quote then
		return text:sub(2, -2)
	end
end

local function line_at(text, pos)
	local _, count = text:sub(1, pos):gsub("\n", "")
	return count + 1
end

local function directive_call(text, directive)
	local search = 1
	while true do
		local start = text:find(directive, search, true)
		if not start then
			return nil
		end
		local after = start + #directive
		local rest = text:sub(after)
		local paren_rel = rest:find("%(")
		if paren_rel and rest:sub(1, paren_rel - 1):match("^%s*$") then
			local paren = after + paren_rel - 1
			local close = find_matching(text, paren, "(", ")")
			if close then
				return text:sub(paren + 1, close - 1), start, close
			end
		end
		search = after
	end
end

local function find_assignments(text)
	local assignments = {}
	local pos = 1
	while pos <= #text do
		local s, e, name = text:find("%$([%a_][%w_]*)%s*=", pos)
		if not s then
			break
		end
		local nxt = text:sub(e + 1, e + 1)
		if nxt == "=" or nxt == ">" then
			pos = e + 1
		else
			local rest = text:sub(e + 1)
			local stop = rest:find("[;\n]") or (#rest + 1)
			local expr = trim(rest:sub(1, stop - 1))
			assignments[#assignments + 1] = { name = name, expr = expr }
			pos = e + 1
		end
	end
	return assignments
end

-- Controller / view data parsing ----------------------------------------------

local function parse_data_map(expr)
	expr = trim(expr)
	if expr == "" then
		return nil
	end
	local compact_inner = expr:match("^compact%s*%((.*)%)$")
	if compact_inner then
		local map = {}
		for name in compact_inner:gmatch("['\"]([%w_]+)['\"]") do
			map[name] = "$" .. name
		end
		return map
	end
	local body
	if expr:sub(1, 1) == "[" and expr:sub(-1) == "]" then
		body = expr:sub(2, -2)
	else
		local inner = expr:match("^array%s*%((.*)%)$")
		if inner then
			body = inner
		end
	end
	if not body then
		return nil
	end
	local map = {}
	for _, entry in ipairs(split_top_level(body)) do
		if entry ~= "" then
			local arrow = find_top_level_arrow(entry)
			if arrow then
				local key = strip_quotes(trim(entry:sub(1, arrow - 1)))
				local value = trim(entry:sub(arrow + 2))
				if key and key ~= "" then
					map[key] = value
				end
			end
		end
	end
	return map
end

local function find_assignment_before(lines, lnum, var_name)
	var_name = var_name:gsub("^%$", "")
	for i = math.min(lnum, #lines), 1, -1 do
		local line = lines[i] or ""
		if line:find("%$" .. vim.pesc(var_name) .. "%s*=[^=>]") then
			return i, trim(line)
		end
	end
	for i = 1, math.min(lnum, #lines) do
		local line = lines[i] or ""
		if line:find("function[^\n]*%$" .. vim.pesc(var_name)) then
			return i, trim(line)
		end
	end
end

local function rg_files(root, args)
	local cmd = { "rg", "-l", "--no-messages" }
	vim.list_extend(cmd, args)
	cmd[#cmd + 1] = "."
	local res = vim.system(cmd, { cwd = root, text = true, env = { GIT_TERMINAL_PROMPT = "0" } }):wait(4000)
	if not res or res.code ~= 0 and res.code ~= 1 then
		return {}
	end
	local files = {}
	for line in (res.stdout or ""):gmatch("[^\n]+") do
		local path = line:gsub("^%./", "")
		files[#files + 1] = vim.fs.normalize(root .. "/" .. path)
	end
	return files
end

local function add_origin(origins, name, origin)
	if not name or name == "" then
		return
	end
	origins[name] = origins[name] or {}
	local list = origins[name]
	local key = table.concat({
		tostring(origin.kind or ""),
		tostring(origin.file or ""),
		tostring(origin.line or origin.jump_line or ""),
		tostring(origin.expr or ""),
	}, "|")
	for _, existing in ipairs(list) do
		local ekey = table.concat({
			tostring(existing.kind or ""),
			tostring(existing.file or ""),
			tostring(existing.line or existing.jump_line or ""),
			tostring(existing.expr or ""),
		}, "|")
		if ekey == key then
			return
		end
	end
	list[#list + 1] = origin
end

local function scan_php_view_data(root, view_name, origins)
	if not view_name then
		return
	end
	local escaped = vim.pesc(view_name)
	local files = rg_files(root, {
		"-F",
		view_name,
		"-g",
		"*.php",
		"-g",
		"!vendor/**",
		"-g",
		"!node_modules/**",
		"-g",
		"!storage/**",
		"-g",
		"!_laravel_idea/**",
		"-g",
		"!.git/**",
	})
	for _, file in ipairs(files) do
		local lines, text = read_file(file)
		if lines and text:find(view_name, 1, true) then
			local rel = relative(root, file)
			-- view('name', ...), view("name", ...), response()->view(...), ->view(...)
			local calls = {}
			for _, pattern in ipairs({
				"view%s*%(%s*['\"]" .. escaped .. "['\"]",
				"->view%s*%(%s*['\"]" .. escaped .. "['\"]",
			}) do
				local init = 1
				while true do
					local s = text:find(pattern, init)
					if not s then
						break
					end
					calls[#calls + 1] = { start = s, data_arg = 2 }
					init = s + 1
				end
			end
			local init = 1
			while true do
				local s = text:find("Route::view%s*%(%s*[^,]+,%s*['\"]" .. escaped .. "['\"]", init)
				if not s then
					break
				end
				calls[#calls + 1] = { start = s, data_arg = 3 }
				init = s + 1
			end
			local seen_calls = {}
			for _, call in ipairs(calls) do
				local paren = text:find("%(", call.start)
				if paren then
					local close = find_matching(text, paren, "(", ")")
					if close then
						local key_call = tostring(call.start) .. ":" .. tostring(close)
						if not seen_calls[key_call] then
							seen_calls[key_call] = true
							local body = text:sub(paren + 1, close - 1)
							local args = split_top_level(body)
							local lnum = line_at(text, call.start)
							local data_arg = args[call.data_arg]
							local data_maps = {}
							if data_arg and trim(data_arg) ~= "" then
								local map = parse_data_map(data_arg)
								if map then
									data_maps[#data_maps + 1] = map
								elseif not trim(data_arg):match("^['\"]") then
									add_origin(origins, "*", {
										kind = "view data (dynamic)",
										file = file,
										relative = rel,
										line = lnum,
										jump_line = lnum,
										expr = trim(data_arg),
										description = "passes dynamic data " .. trim(data_arg),
									})
								end
							end
							-- Chained ->with(...) calls after the view( ... ) call
							local cursor = close + 1
							while true do
								local with_start = text:find("->with%s*%(", cursor)
								if not with_start then
									break
								end
								local with_paren = text:find("%(", with_start)
								if not with_paren then
									break
								end
								local with_close = find_matching(text, with_paren, "(", ")")
								if not with_close then
									break
								end
								local with_body = text:sub(with_paren + 1, with_close - 1)
								local with_args = split_top_level(with_body)
								local first = trim(with_args[1] or "")
								local key = strip_quotes(first)
								if key and with_args[2] then
									data_maps[#data_maps + 1] = { [key] = trim(with_args[2]) }
								else
									local map = parse_data_map(first)
									if map then
										data_maps[#data_maps + 1] = map
									end
								end
								cursor = with_close + 1
							end
							for _, map in ipairs(data_maps) do
								for key, expr in pairs(map) do
									local expr_trim = trim(expr)
									local simple = expr_trim:match("^%$([%a_][%w_]*)$")
									local jump_line = lnum
									local assign_line, assign_text
									if simple then
										assign_line, assign_text = find_assignment_before(lines, lnum, simple)
										if assign_line then
											jump_line = assign_line
										end
									end
									add_origin(origins, key, {
										kind = "view data",
										file = file,
										relative = rel,
										line = lnum,
										jump_line = jump_line,
										expr = expr_trim,
										assign_line = assign_line,
										assign_text = assign_text,
										description = string.format("%s:%d passes '%s' => %s", rel, lnum, key, expr_trim),
									})
								end
							end
						end
					end
				end
			end
		end
	end
end

-- Blade @include / @component data ---------------------------------------------

local BLADE_DATA_DIRECTIVES = {
	include = { directive = "@include", view_arg = 1, data_arg = 2 },
	includeIf = { directive = "@includeIf", view_arg = 1, data_arg = 2 },
	includeIsolated = { directive = "@includeIsolated", view_arg = 1, data_arg = 2, isolated = true },
	includeWhen = { directive = "@includeWhen", view_arg = 2, data_arg = 3 },
	includeUnless = { directive = "@includeUnless", view_arg = 2, data_arg = 3 },
	includeFirst = { directive = "@includeFirst", view_array_arg = 1, data_arg = 2 },
	component = { directive = "@component", view_arg = 1, data_arg = 2 },
	componentFirst = { directive = "@componentFirst", view_array_arg = 1, data_arg = 2 },
}

local function scan_blade_includes(root, view_name, current_file, origins)
	if not view_name then
		return {}
	end
	local inherited = {}
	if vim.fn.executable("rg") ~= 1 then
		return inherited
	end
	local files = rg_files(root, {
		"-F",
		view_name,
		"-g",
		"*.blade.php",
		"-g",
		"!vendor/**",
		"-g",
		"!node_modules/**",
		"-g",
		"!_laravel_idea/**",
	})
	for _, file in ipairs(files) do
		if vim.fs.normalize(file) ~= vim.fs.normalize(current_file) then
			local lines, text = read_file(file)
			if lines and text:find(view_name, 1, true) then
				local rel = relative(root, file)
				for _, def in pairs(BLADE_DATA_DIRECTIVES) do
					local search = 1
					while true do
						local start = text:find(def.directive, search, true)
						if not start then
							break
						end
						local after = start + #def.directive
						local rest = text:sub(after)
						local paren_rel = rest:find("%(")
						if paren_rel and rest:sub(1, paren_rel - 1):match("^%s*$") then
							local paren = after + paren_rel - 1
							local close = find_matching(text, paren, "(", ")")
							if close then
								local body = text:sub(paren + 1, close - 1)
								local args = split_top_level(body)
								local matches_view = false
								if def.view_arg then
									local view_arg = strip_quotes(trim(args[def.view_arg] or ""))
									matches_view = view_arg == view_name
								elseif def.view_array_arg then
									local arr = trim(args[def.view_array_arg] or "")
									for quoted in arr:gmatch("['\"]([^'\"]+)['\"]") do
										if quoted == view_name then
											matches_view = true
										end
									end
								end
								if matches_view then
									local lnum = line_at(text, start)
									local data_arg = args[def.data_arg]
									local data_map = data_arg and parse_data_map(data_arg)
									local directive_name = def.directive
									if not def.isolated and not data_map then
										inherited[#inherited + 1] = {
											kind = "inherited",
											file = file,
											relative = rel,
											line = lnum,
											jump_line = lnum,
											description = string.format("variables inherited from %s at %s:%d", directive_name, rel, lnum),
										}
									end
									if data_map then
										for key, expr in pairs(data_map) do
											add_origin(origins, key, {
												kind = "blade include data",
												file = file,
												relative = rel,
												line = lnum,
												jump_line = lnum,
												expr = trim(expr),
												description = string.format("%s at %s:%d passes '%s' => %s", directive_name, rel, lnum, key, trim(expr)),
											})
										end
									end
								end
								search = close + 1
							else
								search = after
							end
						else
							search = after
						end
					end
				end
				-- @each('view', $collection, 'item', 'empty-view')
				local each_search = 1
				while true do
					local start = text:find("@each", each_search, true)
					if not start then
						break
					end
					local after = start + 5
					local rest = text:sub(after)
					local paren_rel = rest:find("%(")
					if paren_rel and rest:sub(1, paren_rel - 1):match("^%s*$") then
						local paren = after + paren_rel - 1
						local close = find_matching(text, paren, "(", ")")
						if close then
							local args = split_top_level(text:sub(paren + 1, close - 1))
							local first = strip_quotes(trim(args[1] or ""))
							if first == view_name then
								local lnum = line_at(text, start)
								local collection = trim(args[2] or "")
								local item_name = strip_quotes(trim(args[3] or ""))
								if item_name and item_name ~= "" then
									add_origin(origins, item_name, {
										kind = "each item",
										file = file,
										relative = rel,
										line = lnum,
										jump_line = lnum,
										expr = collection,
										description = string.format("@each at %s:%d provides $%s from %s", rel, lnum, item_name, collection),
									})
								end
							end
							each_search = close + 1
						else
							each_search = after
						end
					else
						each_search = after
					end
				end
			end
		end
	end
	return inherited
end

local function scan_extends_children(root, view_name, current_file)
	local list = {}
	if not view_name or vim.fn.executable("rg") ~= 1 then
		return list
	end
	local files = rg_files(root, {
		"-F",
		view_name,
		"-g",
		"*.blade.php",
		"-g",
		"!vendor/**",
		"-g",
		"!node_modules/**",
		"-g",
		"!_laravel_idea/**",
	})
	local pattern = "@extends%s*%(%s*['\"]" .. vim.pesc(view_name) .. "['\"]"
	for _, file in ipairs(files) do
		if vim.fs.normalize(file) ~= vim.fs.normalize(current_file) then
			local _, text = read_file(file)
			if text then
				local s = text:find(pattern)
				if s then
					local lnum = line_at(text, s)
					local rel = relative(root, file)
					list[#list + 1] = {
						kind = "layout child view",
						file = file,
						relative = rel,
						line = lnum,
						jump_line = lnum,
						description = string.format("layout extended by %s:%d — variables are passed to that view", rel, lnum),
					}
				end
			end
		end
	end
	return list
end

-- View::share ------------------------------------------------------------------

local function scan_shared_data(root, origins)
	if vim.fn.executable("rg") ~= 1 then
		return
	end
	local files = rg_files(root, {
		"-e",
		"View::share",
		"-e",
		"->share\\(",
		"-g",
		"*.php",
		"-g",
		"!vendor/**",
		"-g",
		"!node_modules/**",
		"-g",
		"!storage/**",
		"-g",
		"!_laravel_idea/**",
	})
	for _, file in ipairs(files) do
		local _, text = read_file(file)
		if text then
			local rel = relative(root, file)
			local search = 1
			while true do
				local s = text:find("share%s*%(", search)
				if not s then
					break
				end
				local paren = text:find("%(", s)
				local close = paren and find_matching(text, paren, "(", ")")
				if close then
					local args = split_top_level(text:sub(paren + 1, close - 1))
					local lnum = line_at(text, s)
					local first = trim(args[1] or "")
					local key = strip_quotes(first)
					if key and args[2] then
						add_origin(origins, key, {
							kind = "shared (View::share)",
							file = file,
							relative = rel,
							line = lnum,
							jump_line = lnum,
							expr = trim(args[2]),
							description = string.format("View::share at %s:%d sets '%s'", rel, lnum, key),
						})
					else
						local map = parse_data_map(first)
						if map then
							for k, expr in pairs(map) do
								add_origin(origins, k, {
									kind = "shared (View::share)",
									file = file,
									relative = rel,
									line = lnum,
									jump_line = lnum,
									expr = trim(expr),
									description = string.format("View::share at %s:%d sets '%s'", rel, lnum, k),
								})
							end
						end
					end
					search = close + 1
				else
					search = paren and paren + 1 or s + 1
				end
			end
		end
	end
end

-- Component attribute origins --------------------------------------------------

local function scan_component_usage(root, component_name, current_file, origins)
	if not component_name then
		return
	end
	if vim.fn.executable("rg") ~= 1 then
		return
	end
	local tag_dot = "x-" .. component_name
	local tag_dash = "x-" .. component_name:gsub("%.", "-")
	local patterns = {}
	for _, tag in ipairs({ tag_dot, tag_dash }) do
		patterns[#patterns + 1] = "<" .. tag
	end
	local files = {}
	local seen = {}
	for _, pat in ipairs(patterns) do
		for _, file in ipairs(rg_files(root, {
			"-F",
			pat,
			"-g",
			"*.blade.php",
			"-g",
			"!vendor/**",
			"-g",
			"!_laravel_idea/**",
		})) do
			if not seen[file] then
				seen[file] = true
				files[#files + 1] = file
			end
		end
	end
	for _, file in ipairs(files) do
		if vim.fs.normalize(file) ~= vim.fs.normalize(current_file) then
			local _, text = read_file(file)
			if text then
				local rel = relative(root, file)
				for _, tag in ipairs({ tag_dot, tag_dash }) do
					local needle = "<" .. tag
					local search = 1
					while true do
						local s = text:find(needle, search, true)
						if not s then
							break
						end
						local after = text:sub(s + #needle, s + #needle)
						if after == "" or after:match("[%s>/]") then
							local close = s + #needle
							local quote = nil
							while close <= #text do
								local ch = text:sub(close, close)
								if quote then
									if ch == quote then
										quote = nil
									end
								elseif ch == "'" or ch == '"' then
									quote = ch
								elseif ch == ">" then
									break
								end
								close = close + 1
							end
							local tag_text = text:sub(s, close)
							local lnum = line_at(text, s)
							-- dynamic attributes: :prop="expr" or ::prop="expr"
							local attr_search = 1
							while true do
								local as, ae, raw_name, expr = tag_text:find("::?([%a_][%w_%-_:%.]*)%s*=%s*\"([^\"]*)\"", attr_search)
								if not as then
									as, ae, raw_name, expr = tag_text:find("::?([%a_][%w_%-_:%.]*)%s*=%s*'([^']*)'", attr_search)
								end
								if not as then
									break
								end
								local prop = vim.trim(raw_name):gsub("^:", "")
								if prop ~= "" then
									add_origin(origins, prop, {
										kind = "component attribute",
										file = file,
										relative = rel,
										line = lnum,
										jump_line = lnum,
										expr = expr,
										description = string.format("component attribute :%s=\"%s\" at %s:%d", prop, expr, rel, lnum),
									})
								end
								attr_search = ae + 1
							end
							-- static attributes: prop="value"
							local static_search = tag_text:find("^<[^%s>]+") or 1
							while true do
								local ss, se, props_attr, value = tag_text:find("%s([%a_][%w_%-_:%.]*)%s*=%s*\"([^\"]*)\"", static_search)
								if not ss then
									ss, se, props_attr, value = tag_text:find("%s([%a_][%w_%-_:%.]*)%s*=%s*'([^']*)'", static_search)
								end
								if not ss then
									break
								end
								if props_attr ~= "class" and props_attr ~= "style" then
									add_origin(origins, props_attr, {
										kind = "component attribute",
										file = file,
										relative = rel,
										line = lnum,
										jump_line = lnum,
										expr = value,
										description = string.format("component attribute %s=\"%s\" at %s:%d", props_attr, value, rel, lnum),
									})
								end
								static_search = se + 1
							end
							search = close + 1
						else
							search = s + #needle
						end
					end
				end
			end
		end
	end
end

-- Current buffer analysis ------------------------------------------------------

local function strip_comments_from_line(line, state)
	local out = line
	if state.in_comment then
		local end_pos = out:find("--}}", 1, true)
		if not end_pos then
			return ""
		end
		out = out:sub(end_pos + 4)
		state.in_comment = false
	end
	while true do
		local start_pos = out:find("{{--", 1, true)
		if not start_pos then
			break
		end
		local end_pos = out:find("--}}", start_pos + 4, true)
		if end_pos then
			out = out:sub(1, start_pos - 1) .. out:sub(end_pos + 4)
		else
			out = out:sub(1, start_pos - 1)
			state.in_comment = true
			break
		end
	end
	return out
end

local function analyze_buffer(buf)
	local lines = vim.api.nvim_buf_get_lines(buf, 0, -1, false)
	local vars = {}
	local order = {}
	local loop_lines = {}
	local php_block = false
	local state = { in_comment = false }

	local function ensure(name)
		if not vars[name] then
			vars[name] = {
				name = name,
				uses = {},
				uses_seen = {},
				locals = {},
				first_line = nil,
			}
			order[#order + 1] = name
		end
		return vars[name]
	end

	local function add_local(name, origin)
		local var = ensure(name)
		for _, existing in ipairs(var.locals) do
			if existing.kind == origin.kind and existing.line == origin.line and existing.expr == origin.expr then
				return
			end
		end
		var.locals[#var.locals + 1] = origin
	end

	for lnum, raw in ipairs(lines) do
		local line = strip_comments_from_line(raw, state)
		local trimmed = trim(line)
		-- @verbatim blocks are not Blade/PHP
		if trimmed:find("@verbatim", 1, true) then
			state.in_verbatim = true
		end
		if not state.in_verbatim then
			-- collect variable usages
			for name in line:gmatch("%$([%a_][%w_]*)") do
				if not (lnum > 1 and raw:sub(1, 1) == "\\") then
					local var = ensure(name)
					if not var.first_line then
						var.first_line = lnum
					end
					if not var.uses_seen[lnum] then
						var.uses_seen[lnum] = true
						var.uses[#var.uses + 1] = { lnum = lnum, text = trim(raw) }
					end
				end
			end

			-- @foreach / @forelse loop variables
			for _, directive in ipairs({ "@foreach", "@forelse" }) do
				local inner = directive_call(line, directive)
				if inner then
					local as_part = inner:match("%sas%s+(.+)$")
					if as_part then
						for name in as_part:gmatch("%$([%a_][%w_]*)") do
							add_local(name, {
								kind = "loop variable",
								line = lnum,
								expr = trimmed,
								description = string.format("%s loop at line %d", directive, lnum),
							})
						end
					end
					loop_lines[#loop_lines + 1] = lnum
					add_local("loop", {
						kind = "loop helper",
						line = lnum,
						expr = trimmed,
						description = string.format("Laravel $loop variable for %s at line %d", directive, lnum),
					})
				end
			end

			local for_inner = directive_call(line, "@for")
			if for_inner then
				local init = for_inner:match("^(.-);")
				if init then
					for name in init:gmatch("%$([%a_][%w_]*)") do
						add_local(name, {
							kind = "loop variable",
							line = lnum,
							expr = trimmed,
							description = string.format("@for loop at line %d", lnum),
						})
					end
				end
			end

			for _, spec in ipairs({
				{ directive = "@props", kind = "component prop", description = "component @props" },
				{ directive = "@aware", kind = "aware prop", description = "component @aware" },
			}) do
				local inner = directive_call(line, spec.directive)
				if inner then
					for key in inner:gmatch("['\"]([%a_][%w_]*)['\"]") do
						add_local(key, {
							kind = spec.kind,
							line = lnum,
							expr = trimmed,
							description = string.format("%s at line %d", spec.description, lnum),
						})
					end
				end
			end

			for _, directive in ipairs({ "@session", "@context" }) do
				local inner = directive_call(line, directive)
				if inner then
					add_local("value", {
						kind = "directive value",
						line = lnum,
						expr = trimmed,
						description = string.format("%s value at line %d", directive, lnum),
					})
				end
			end

			local error_inner = directive_call(line, "@error")
			if error_inner then
				add_local("message", {
					kind = "validation error",
					line = lnum,
					expr = trimmed,
					description = string.format("@error message at line %d", lnum),
				})
			end

			-- @php blocks and inline @php(...)
			local inline_php = directive_call(line, "@php")
			if inline_php then
				for _, assign in ipairs(find_assignments(inline_php)) do
					add_local(assign.name, {
						kind = "local assignment",
						line = lnum,
						expr = assign.expr,
						description = string.format("@php assignment at line %d", lnum),
					})
				end
			elseif trimmed:match("^@php%s*$") or line:find("@php%s*$") then
				php_block = true
			end
			if trimmed:find("@endphp", 1, true) then
				php_block = false
			end
			if php_block or trimmed:find("@endphp", 1, true) then
				for _, assign in ipairs(find_assignments(line)) do
					add_local(assign.name, {
						kind = "local assignment",
						line = lnum,
						expr = assign.expr,
						description = string.format("@php assignment at line %d", lnum),
					})
				end
			end

			-- inline PHP tags
			if line:find("<?php", 1, true) or line:find("<?=", 1, true) then
				for _, assign in ipairs(find_assignments(line)) do
					add_local(assign.name, {
						kind = "local assignment",
						line = lnum,
						expr = assign.expr,
						description = string.format("PHP assignment at line %d", lnum),
					})
				end
			end

			-- closure / arrow function parameters
			for params in line:gmatch("fn%s*%(([^%)]*)%)") do
				for name in params:gmatch("%$([%a_][%w_]*)") do
					add_local(name, {
						kind = "closure parameter",
						line = lnum,
						expr = trimmed,
						description = string.format("closure parameter at line %d", lnum),
					})
				end
			end
			for params in line:gmatch("function%s*%(([^%)]*)%)") do
				for name in params:gmatch("%$([%a_][%w_]*)") do
					add_local(name, {
						kind = "closure parameter",
						line = lnum,
						expr = trimmed,
						description = string.format("closure parameter at line %d", lnum),
					})
				end
			end

			-- plain assignments not in a @php block (e.g. inline PHP tags)
			if not php_block then
				for _, assign in ipairs(find_assignments(line)) do
					-- avoid treating Blade directive syntax like @foreach ($a as $b = ...) as assignment
					if not trimmed:match("^@") then
						add_local(assign.name, {
							kind = "local assignment",
							line = lnum,
							expr = assign.expr,
							description = string.format("assignment at line %d", lnum),
						})
					end
				end
			end
		end
		if trimmed:find("@endverbatim", 1, true) then
			state.in_verbatim = false
		end
	end

	-- @each('view', $items, 'item') definitions in the current file aren't relevant
	return lines, vars, order, loop_lines
end

local function strip_var(name)
	return name:gsub("^%$", "")
end

local function summarize_origin(origin)
	if origin then
		return origin.description or origin.kind or "unknown"
	end
	return "unresolved"
end

local function origin_jump(origin)
	if origin and origin.file and vim.fn.filereadable(origin.file) == 1 then
		return origin.file, origin.jump_line or origin.line or 1
	end
end

local function build_preview(var, origins, current_file, root)
	local lines = {}
	lines[#lines + 1] = "# $" .. var.name
	lines[#lines + 1] = ""
	if #var.uses > 0 then
		lines[#lines + 1] = "Used in `" .. relative(root, current_file) .. "`:"
		lines[#lines + 1] = ""
		for i = 1, math.min(#var.uses, 8) do
			local use = var.uses[i]
			lines[#lines + 1] = string.format("- line %d: `%s`", use.lnum, use.text)
		end
		if #var.uses > 8 then
			lines[#lines + 1] = string.format("- … %d more uses", #var.uses - 8)
		end
		lines[#lines + 1] = ""
	end
	lines[#lines + 1] = "## Where it comes from"
	lines[#lines + 1] = ""
	for _, origin in ipairs(origins) do
		lines[#lines + 1] = string.format("- **%s** — `%s:%d`", origin.kind or "origin", origin.relative or origin.file or "?", origin.line or 0)
		if origin.expr and origin.expr ~= "" then
			lines[#lines + 1] = "  - `" .. origin.expr .. "`"
		end
		if origin.assign_line and origin.assign_line ~= origin.line then
			lines[#lines + 1] = string.format("  - assignment at `%s:%d`: `%s`", origin.relative or origin.file or "?", origin.assign_line, origin.assign_text or "")
		end
		if origin.description and origin.description ~= "" then
			lines[#lines + 1] = "  - " .. origin.description
		end
	end
	return table.concat(lines, "\n"), "markdown"
end

local function analyze(root, file, buf)
	local lines, vars, order, loop_lines = analyze_buffer(buf)
	local view_name = view_name_for(file, root)
	local component_name = component_name_for(file, root)

	local project_origins = {}
	scan_php_view_data(root, view_name, project_origins)
	local inherited = scan_blade_includes(root, view_name, file, project_origins)
	scan_shared_data(root, project_origins)
	scan_component_usage(root, component_name, file, project_origins)

	local wildcard = project_origins["*"]
	project_origins["*"] = nil
	local layout_children = scan_extends_children(root, view_name, file)

	local results = {}
	for _, name in ipairs(order) do
		local var = vars[name]
		if #var.uses > 0 then
			local origins = {}
		-- local definitions first
		for _, local_origin in ipairs(var.locals) do
			local origin = vim.tbl_extend("force", {
				file = file,
				relative = relative(root, file),
				line = local_origin.line,
				jump_line = local_origin.line,
			}, local_origin)
			origins[#origins + 1] = origin
		end
		-- project origins
		if project_origins[name] then
			for _, origin in ipairs(project_origins[name]) do
				origins[#origins + 1] = origin
			end
		end
		-- Laravel shared variables fallback
		if #origins == 0 then
			if name == "errors" then
				origins[#origins + 1] = {
					kind = "shared (Laravel)",
					description = "Validation error bag shared by Laravel's ShareErrorsFromSession middleware",
				}
			elseif name == "message" then
				origins[#origins + 1] = {
					kind = "shared (Laravel)",
					description = "Validation error message (usually inside @error)",
				}
			elseif name == "loop" then
				origins[#origins + 1] = {
					kind = "shared (Laravel)",
					description = "Laravel $loop variable available inside @foreach / @forelse",
					line = loop_lines[1] or 1,
					file = file,
					relative = relative(root, file),
				}
			elseif name == "slot" or name == "attributes" or name == "component" then
				origins[#origins + 1] = {
					kind = "component variable",
					description = "Provided by Blade components ($" .. name .. ")",
				}
			end
		end
			-- inherited include scope fallback
			if #origins == 0 and #inherited > 0 then
				for i = 1, math.min(#inherited, 2) do
					origins[#origins + 1] = inherited[i]
				end
			end
			-- layout extended by child views fallback
			if #origins == 0 and #layout_children > 0 then
				for i = 1, math.min(#layout_children, 3) do
					origins[#origins + 1] = layout_children[i]
				end
			end
			-- dynamic view data wildcard
			if #origins == 0 and wildcard then
				for _, origin in ipairs(wildcard) do
					origins[#origins + 1] = origin
				end
			end
			if #origins == 0 then
				origins[#origins + 1] = {
					kind = "unresolved",
					description = "No static origin found (may come from a view composer, Mailable viewData(), dynamic data, or runtime scope)",
				}
			end
			results[#results + 1] = {
				name = name,
				var = var,
				origins = origins,
			}
		end
	end
	return results, view_name
end

local function open_origin(origin)
	local file, lnum = origin_jump(origin)
	if not file then
		vim.notify(origin.description or "This variable has no file origin", vim.log.levels.INFO)
		return
	end
	local current = vim.api.nvim_buf_get_name(0)
	if vim.fs.normalize(file) ~= vim.fs.normalize(current) then
		vim.cmd("vsplit " .. vim.fn.fnameescape(file))
	end
	local count = vim.api.nvim_buf_line_count(0)
	vim.api.nvim_win_set_cursor(0, { math.max(1, math.min(lnum, count)), 0 })
	vim.cmd("normal! zz")
end

function M.inspect()
	local file = vim.api.nvim_buf_get_name(0)
	if vim.bo.filetype ~= "blade" and not file:match("%.blade%.php$") then
		vim.notify("Blade vars: open a Blade template first", vim.log.levels.WARN)
		return
	end
	local root = find_root()
	if not root then
		vim.notify("Blade vars: not inside a Laravel project", vim.log.levels.WARN)
		return
	end
	local results, view_name = analyze(root, file, vim.api.nvim_get_current_buf())
	if #results == 0 then
		vim.notify("Blade vars: no variables found in this template", vim.log.levels.INFO)
		return
	end
	local items = {}
	for _, result in ipairs(results) do
		local origins = result.origins
		local first = origins[1]
		local desc
		if first.kind == "unresolved" then
			desc = "unresolved — no static origin found"
		else
			desc = summarize_origin(first)
			if #origins > 1 then
				desc = desc .. string.format("  (+%d more)", #origins - 1)
			end
		end
		local preview_text, preview_ft = build_preview(result.var, origins, file, root)
		local labels = {}
		for _, origin in ipairs(origins) do
			labels[#labels + 1] = tostring(origin.kind or "") .. " " .. tostring(origin.description or "") .. " " .. tostring(origin.expr or "")
		end
		items[#items + 1] = {
			text = "$" .. result.name .. " " .. table.concat(labels, " ") .. " variable blade",
			label = "$" .. result.name,
			desc = desc,
			icon = first.kind == "unresolved" and "?" or "$",
			result = result,
			preview = { text = preview_text, ft = preview_ft },
		}
	end
	local title = "Blade variables"
	if view_name then
		title = title .. " · " .. view_name
	end
	return require("snacks").picker.pick({
		title = title,
		prompt = "$ ",
		items = items,
		layout = { preset = "mistcode" },
		preview = "preview",
		format = function(item)
			local icon_hl = item.icon == "?" and "OpenCodeToolErrorText" or "OpenCodePaletteIcon"
			return {
				{ (item.icon or "$") .. "  ", icon_hl },
				{ item.label, "OpenCodePaletteLabel" },
				{ "  " .. (item.desc or ""), "OpenCodePaletteDesc" },
			}
		end,
		matcher = { sort_empty = false },
		confirm = function(picker, item)
			picker:close()
			if not item then
				return
			end
			vim.schedule(function()
				open_origin(item.result.origins[1])
			end)
		end,
	})
end

function M.setup()
	vim.api.nvim_create_user_command("BladeVars", function()
		M.inspect()
	end, { desc = "Show Blade variable origins", force = true })
end

M._internal = {
	analyze = analyze,
	analyze_buffer = analyze_buffer,
	parse_data_map = parse_data_map,
	find_root = find_root,
	view_name_for = view_name_for,
	component_name_for = component_name_for,
}

return M
