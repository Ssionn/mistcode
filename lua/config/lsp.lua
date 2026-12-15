local M = {}

-- Optional local secrets live in an untracked `secrets.lua` next to init.lua:
--   return { intelephense_licence_key = "..." }
local secrets = {}
do
	local chunk = loadfile(vim.fs.joinpath(vim.fn.stdpath("config"), "secrets.lua"))
	if chunk then
		local ok, value = pcall(chunk)
		if ok and type(value) == "table" then
			secrets = value
		end
	end
end

function M.setup()
	-- Give every server blink.cmp's capabilities before enabling any of them.
	local has_blink, blink = pcall(require, "blink.cmp")
	if has_blink and blink.get_lsp_capabilities then
		vim.lsp.config("*", { capabilities = blink.get_lsp_capabilities() })
	end

	local intelephense_init = {}
	if type(secrets.intelephense_licence_key) == "string" and secrets.intelephense_licence_key ~= "" then
		intelephense_init.licenceKey = secrets.intelephense_licence_key
	end

	vim.lsp.config.intelephense = {
		init_options = intelephense_init,
		settings = {
			intelephense = {
				files = {
					-- Keep the default excludes and ignore Laravel Idea's generated stubs.
					exclude = {
						"**/.git/**",
						"**/.svn/**",
						"**/.hg/**",
						"**/CVS/**",
						"**/.DS_Store/**",
						"**/node_modules/**",
						"**/bower_components/**",
						"**/vendor/**/{Tests,tests}/**",
						"**/.history/**",
						"**/vendor/**/vendor/**",
						"**/vendor/_laravel_idea/**",
					},
				},
				references = {
					exclude = { "**/vendor/**", "**/vendor/_laravel_idea/**" },
				},
			},
		},
	}

	-- The global `typescript` install is v7 (the native Go compiler), so it ships
	-- no tsserver.js and typescript-language-server cannot drive it. The native
	-- binary speaks LSP itself, so `tsgo-native` (~/.local/bin) launches it.
	vim.lsp.config("ts_ls", {
		cmd = { vim.fn.expand("~/.local/bin/tsgo-native") },
		init_options = {},
	})

	-- C / C++ / Objective-C
	vim.lsp.config("clangd", {
		cmd = { "clangd" },
		filetypes = { "c", "cpp", "objc", "objcpp" },
		root_dir = function(bufnr, on_dir)
			on_dir(vim.fs.root(bufnr, { "compile_commands.json", ".git" }))
		end,
	})

	-- Rust (rust-analyzer is a rustup component: `rustup component add rust-analyzer`)
	vim.lsp.config("rust_analyzer", {
		settings = {
			["rust-analyzer"] = {
				cargo = { allFeatures = true },
			},
		},
	})

	-- Laravel LSP: first-party framework-aware server for PHP + Blade.
	-- Install with: composer global require laravel/lsp
	if vim.fn.executable("laravel-lsp") == 1 then
		vim.lsp.config("laravel_lsp", {
			cmd = { "laravel-lsp" },
			filetypes = { "php", "blade" },
			root_markers = { "artisan", "composer.json", ".git" },
		})
	end

	-- Blade LSP: Blade components, views, directives and embedded PHP.
	-- Install with: npm install -g blade-lsp
	if vim.fn.executable("blade-lsp") == 1 then
		local embedded = {
			enableLaravelIntegration = true,
			enableEmbeddedPhpBridge = vim.fn.executable("intelephense") == 1,
		}
		if embedded.enableEmbeddedPhpBridge then
			embedded.embeddedPhpBackend = "intelephense"
			local init = {}
			if type(secrets.intelephense_licence_key) == "string" and secrets.intelephense_licence_key ~= "" then
				init.licenceKey = secrets.intelephense_licence_key
			end
			embedded.intelephense = {
				initializationOptions = init,
			}
		end
		vim.lsp.config("blade_lsp", {
			cmd = { "blade-lsp", "--stdio" },
			filetypes = { "blade" },
			root_markers = { "artisan", "composer.json", ".git" },
			init_options = embedded,
		})
	end

	-- HTML/CSS/JS intelligence inside Blade templates and regular HTML.
	if vim.fn.executable("vscode-html-language-server") == 1 then
		vim.lsp.config("html", {
			filetypes = { "html", "blade" },
			init_options = {
				configurationSection = { "html", "css", "javascript" },
				embeddedLanguages = { css = true, javascript = true },
				provideFormatter = true,
			},
		})
	end

	local servers = { "lua_ls", "intelephense", "ts_ls", "clangd", "rust_analyzer" }
	if vim.fn.executable("laravel-lsp") == 1 then
		table.insert(servers, "laravel_lsp")
	end
	if vim.fn.executable("blade-lsp") == 1 then
		table.insert(servers, "blade_lsp")
	end
	if vim.fn.executable("vscode-html-language-server") == 1 then
		table.insert(servers, "html")
	end
	vim.lsp.enable(servers)

	-- Keep Laravel Idea helper stubs out of references quickfix lists.
	local base_references = vim.lsp.handlers["textDocument/references"]
	if base_references and not vim.g.mistcode_filtered_references then
		vim.g.mistcode_filtered_references = true
		vim.lsp.handlers["textDocument/references"] = function(err, result, ctx, config)
			if type(result) == "table" then
				result = vim.tbl_filter(function(loc)
					local uri = loc and (loc.uri or loc.targetUri) or ""
					return not uri:find("_laravel_idea", 1, true)
				end, result)
			end
			return base_references(err, result, ctx, config)
		end
	end

	vim.api.nvim_create_autocmd("LspAttach", {
		group = vim.api.nvim_create_augroup("mistcode.lsp", { clear = true }),
		callback = function(args)
			local client = vim.lsp.get_client_by_id(args.data.client_id)
			if not client then
				return
			end

			client.server_capabilities.semanticTokensProvider = nil

			local opts = { buffer = args.buf }
			vim.keymap.set("n", "<S-k>", vim.lsp.buf.hover, vim.tbl_extend("force", opts, { desc = "LSP hover" }))
			vim.keymap.set("n", "gd", vim.lsp.buf.definition, vim.tbl_extend("force", opts, { desc = "LSP definition" }))
			vim.keymap.set("n", "gr", vim.lsp.buf.references, vim.tbl_extend("force", opts, { desc = "LSP references" }))
			vim.keymap.set("n", "gi", vim.lsp.buf.implementation, vim.tbl_extend("force", opts, { desc = "LSP implementation" }))
			vim.keymap.set({ "n", "v" }, "<leader>ca", vim.lsp.buf.code_action, vim.tbl_extend("force", opts, { desc = "Code action" }))
			vim.keymap.set("n", "<leader>cr", vim.lsp.buf.rename, vim.tbl_extend("force", opts, { desc = "Rename symbol" }))
			vim.keymap.set("n", "<leader>co", function()
				vim.lsp.buf.code_action({
					context = { only = { "source.organizeImports", "source.organizeImports.builtin" } },
					apply = true,
				})
			end, vim.tbl_extend("force", opts, { desc = "Organize imports" }))
			vim.keymap.set("n", "<leader>cd", function()
				vim.diagnostic.open_float({ scope = "line", border = "rounded", source = true })
			end, vim.tbl_extend("force", opts, { desc = "Line diagnostics" }))
			vim.keymap.set("n", "<leader>cu", function()
				require("snacks").picker.lsp_references()
			end, vim.tbl_extend("force", opts, { desc = "Find usages" }))
			vim.keymap.set("n", "<leader>ch", function()
				local enabled = vim.lsp.inlay_hint.is_enabled({ bufnr = args.buf })
				vim.lsp.inlay_hint.enable(not enabled, { bufnr = args.buf })
				vim.notify("Inlay hints " .. (enabled and "off" or "on"), vim.log.levels.INFO)
			end, vim.tbl_extend("force", opts, { desc = "Toggle inlay hints" }))

			if client:supports_method("textDocument/completion") and client.server_capabilities.completionProvider then
				local chars = {}
				for i = 32, 126 do
					table.insert(chars, string.char(i))
				end
				client.server_capabilities.completionProvider.triggerCharacters = chars
			end
		end,
	})

	vim.diagnostic.config({
		severity_sort = true,
		virtual_text = {
			spacing = 4,
			prefix = "●",
			source = "if_many",
		},
		signs = {
			text = {
				[vim.diagnostic.severity.ERROR] = "E",
				[vim.diagnostic.severity.WARN] = "W",
				[vim.diagnostic.severity.INFO] = "I",
				[vim.diagnostic.severity.HINT] = "H",
			},
		},
		underline = true,
		float = {
			border = "rounded",
			source = true,
		},
	})
end

return M
