# Mistcode

A focused Neovim configuration with a calm, big-screen UI built around the Mistcode colorscheme.

## Features

- **Mistcode colorscheme** with dark and light palettes, plus selectable themes: Mistcode (default), Tokyo Night, Catppuccin, Nord, Gruvbox and Rosé Pine (`:Theme` or `<leader>ct`).
- **Dashboard** with a switchable workspace card (`p`), git status, recent files and quick actions.
- **Command palette** (`<leader>a` / `<leader>o`) combining OpenCode actions with files, search, git, projects, branches, editor and theme commands.
- **OpenCode integration** as a custom side page: live transcript, markdown with syntax-highlighted code blocks, collapsible reasoning, expandable tool output, inline permission prompts, multiline composer, diff review and auto-jump to referenced files.
- **Branch selector** (`<leader>gB`) inspired by PhpStorm's branch widget: recent/local/remote branches, upstream tracking, worktree badges, create/delete/fetch, and dirty-tree stash-and-switch.
- **Project selector** (`p` on the dashboard or `:Projects`) to change the active workspace.
- **Complete Laravel Blade support**: Blade tree-sitter highlighting with PHP/HTML injections, first-party **Laravel LSP** (routes, views, components, translations, config, Inertia, Eloquent), **Blade LSP** (components, views, directives + embedded PHP bridge via Intelephense), **HTML/CSS/JS LSP** inside Blade, **blade-formatter** via conform (`<leader>p`), 60+ Blade snippets, a searchable offline **Laravel 13.x Blade documentation** browser (`:BladeDocs` / `<leader>hb`, cached locally from `laravel/docs`), and a **Blade variable origin inspector** (`:BladeVars` / `<leader>hv`) that traces template variables back to controllers, `Route::view`, `response()->view`, Mailable view calls, `@include` data arrays, component attributes, loops, `@props`, `@php` assignments and shared Laravel variables. Runtime-only sources (view composers, dynamic data) are reported as unresolved.
- **Markdown viewer**: toggle the current Markdown buffer between raw source and a rendered in-buffer viewer with `<leader>mv` / `:MarkdownView` (headings, code blocks, tables, callouts, checkboxes, quotes, links, wrapping and a cleaner window layout). Uses `render-markdown.nvim` with Mistcode-themed highlights; raw mode is the default.
- **Snacks** pickers, explorer, terminal, input and notifier; **noice**, **flash**, **grug-far**, **blink.cmp**, **treesitter**, **conform**, **gitsigns**, **lualine**, **bufferline**, **which-key**.
- **LSP** for Lua, PHP/Blade/Laravel, TypeScript, C/C++ and Rust; inlay hints (`<leader>ch`), usages (`<leader>cu`), code actions, rename and diagnostics.

## Requirements

- Neovim 0.11+ (uses `vim.lsp.config`, `vim.fs.root`, etc.)
- `git` (plugins install automatically through lazy.nvim)
- Optional: `ripgrep`, `fd`, `lazygit`, `opencode` CLI
- For PHP: Intelephense (licence key optional, see below)
- For Laravel / Blade:
  - `composer global require laravel/lsp` (first-party Laravel LSP)
  - `npm install -g blade-lsp blade-formatter` (Blade LSP + formatter)
  - `vscode-html-language-server` from `vscode-langservers-extracted` (HTML/CSS/JS in Blade)
- For TypeScript: `tsgo-native` wrapper at `~/.local/bin/tsgo-native` (or adjust `lua/config/lsp.lua` for your TypeScript install)

## Installation

Back up any existing config first, then:

```sh
git clone https://github.com/Ssionn/mistcode.git ~/.config/nvim
nvim
```

On first launch lazy.nvim bootstraps itself and installs the plugins from `lazy-lock.json`.

### Local secrets

Optional personal keys are loaded from `~/.config/nvim/secrets.lua`, which is gitignored:

```lua
return {
  intelephense_licence_key = "YOUR_KEY",
}
```

## Keymaps

| Key | Action |
| --- | --- |
| `<leader>a` / `<leader>o` | Command palette |
| `<leader>O` | Toggle OpenCode side panel |
| `<leader>gB` | Branch selector |
| `<leader>hb` | Laravel Blade documentation |
| `<leader>hv` | Blade variable origins |
| `<leader>mv` | Toggle Markdown viewer |
| `<leader>ct` | Theme picker |
| `<leader>cb` | Toggle dark / light |
| `<leader>ff` / `<leader>fg` | Find files / live grep |
| `<leader>fr` | Recent files |
| `<leader>bb` | Buffers |
| `<leader>e` | Explorer |
| `<leader>tt` | Terminal |
| `<leader>gS` / `<leader>gl` | Git status / git log |
| `<leader>lg` | Lazygit |
| `<leader>lz` | Lazy |
| `<leader>zz` | Zen mode |
| `<leader>w` | Close buffer |

Dashboard keys: `f` files, `g` grep, `e` explorer, `r` recent, `n` new file, `a` command palette, `b` branch selector, `t` terminal, `l` Lazy, `p` project selector, `1–5` recent files, `Q` quit. OpenCode page keys: `i`/`a` compose, `Enter` activate link/permission, `t` toggle details, `x` interrupt, `m` model, `A` agent, `n` new chat, `s` sessions, `d` session changes, `?` shortcuts, `q` hide.

### Laravel Blade commands

- `:BladeDocs` — searchable Blade documentation sections with previews (downloads and caches the full Laravel 13.x Blade docs on first use)
- `:BladeDocs full` — open the complete Blade docs Markdown in a split
- `:BladeDocs refresh` — re-download the latest cached docs
- `<leader>p` — format the current Blade template with `blade-formatter`
- `:BladeVars` / `<leader>hv` — inspect where every variable in the current Blade template comes from (controller/view data with assignment line, `View::share`, `@include` data, component attributes, loops, `@props`, `@php`, closure parameters, validation variables). Selecting a variable jumps to its source in a split; runtime-only variables are flagged `unresolved`.

Blade snippets are in `snippets/blade.json` and load automatically through blink.cmp (type `@if`, `@foreach`, `@component`, `@csrf`, `@props`, etc. and accept the completion).

### Markdown viewer

Press `<leader>mv` (or run `:MarkdownView`, `:MarkdownView on|off`, or use the Command palette → **Toggle markdown view**) in any Markdown buffer to switch between raw Markdown and a rendered viewer. The viewer hides line numbers/signs/cursorline, wraps text, and renders headings, code blocks, tables, callouts, checkboxes, quotes and links using Mistcode theme colors. It works in the Blade docs browser too.
