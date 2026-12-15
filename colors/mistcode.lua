-- Mistcode colorscheme for Neovim.
--
-- Colors come from lua/mistcode/palette.lua: app chrome adapted from T3 Code's
-- standard palette, Pierre Dark / t3-light for syntax, and T3 Code's terminal
-- palette for ANSI colors. Supports `:set background=dark` and `:set background=light`.

local palette = require("mistcode.themes")
local p = palette.get()
local r, s = p.r, p.s
local light = p.appearance == "light"

vim.cmd("hi clear")
if vim.fn.exists("syntax_on") == 1 then
	vim.cmd("syntax reset")
end
vim.o.termguicolors = true
vim.g.colors_name = "mistcode"

local set = vim.api.nvim_set_hl
local function hl(name, spec)
	set(0, name, spec)
end
local function link(name, target)
	set(0, name, { link = target })
end
local function mix(fg, bg, a)
	return palette.mix(fg, bg, a)
end

local accent_text = light and r.accent or r.updateForeground
local float_border = mix(r.text, r.border, 0.12)
local line_nr = mix(r.textMuted, r.canvas, 0.45)
local cursorline_bg = light and r.accentSurface or r.surface
local menu_sel = mix(r.accent, r.surface, light and 0.14 or 0.24)
local highlight_bg = mix(r.text, r.canvas, light and 0.07 or 0.09)
local match_bg = mix(r.accent, r.canvas, light and 0.16 or 0.26)

local git_add = light and "#18a46c" or "#0dbe4e"
local git_change = light and r.accent or r.updateForeground
local git_delete = light and "#d52c36" or r.error
local diff_add_bg = mix(git_add, r.canvas, light and 0.14 or 0.15)
local diff_change_bg = mix(git_change, r.canvas, light and 0.12 or 0.14)
local diff_delete_bg = r.errorSurface
local diff_add_inline = mix(git_add, r.canvas, light and 0.28 or 0.30)
local diff_change_inline = mix(git_change, r.canvas, light and 0.24 or 0.26)
local diff_delete_inline = mix(r.error, r.canvas, light and 0.24 or 0.28)
local diff_text_bg = mix(git_change, r.canvas, light and 0.30 or 0.34)

-- Editor core -----------------------------------------------------------------

hl("Normal", { fg = r.text, bg = r.canvas })
hl("NormalNC", { fg = r.text, bg = r.canvas })
hl("NormalFloat", { fg = r.text, bg = r.surface })
hl("FloatBorder", { fg = float_border, bg = r.surface })
hl("FloatTitle", { fg = r.text, bg = r.surface, bold = true })
hl("FloatFooter", { fg = r.textMuted, bg = r.surface })
hl("Cursor", { fg = r.canvas, bg = r.terminalCursor })
hl("lCursor", { fg = r.canvas, bg = r.terminalCursor })
hl("CursorIM", { fg = r.canvas, bg = r.terminalCursor })
hl("TermCursor", { fg = r.canvas, bg = r.terminalCursor })
hl("TermCursorNC", { fg = r.canvas, bg = r.terminalCursor })
hl("CursorLine", { bg = cursorline_bg })
hl("CursorColumn", { bg = cursorline_bg })
hl("ColorColumn", { bg = cursorline_bg })
hl("LineNr", { fg = line_nr, bg = r.canvas })
hl("LineNrAbove", { fg = line_nr, bg = r.canvas })
hl("LineNrBelow", { fg = line_nr, bg = r.canvas })
hl("CursorLineNr", { fg = r.text, bg = cursorline_bg, bold = true })
hl("CursorLineSign", { bg = cursorline_bg })
hl("CursorLineFold", { bg = cursorline_bg })
hl("SignColumn", { fg = r.textMuted, bg = r.canvas })
hl("FoldColumn", { fg = line_nr, bg = r.canvas })
hl("Folded", { fg = r.textMuted, bg = r.surface })
hl("WinSeparator", { fg = r.border, bg = r.canvas })
hl("VertSplit", { fg = r.border, bg = r.canvas })
hl("Visual", { bg = r.terminalSelection })
hl("VisualNOS", { bg = r.terminalSelection })
hl("Search", { fg = r.searchMatchForeground, bg = r.searchMatchBackground })
hl("IncSearch", { fg = r.searchMatchActiveForeground, bg = r.searchMatchActiveBackground, bold = true })
hl("CurSearch", { fg = r.searchMatchActiveForeground, bg = r.searchMatchActiveBackground, bold = true })
hl("Substitute", { fg = r.searchMatchActiveForeground, bg = r.searchMatchActiveBackground })
hl("MatchParen", { fg = r.text, bg = match_bg, bold = true })
hl("Pmenu", { fg = r.text, bg = r.surface })
hl("PmenuSel", { fg = r.text, bg = menu_sel })
hl("PmenuKind", { fg = r.textMuted, bg = r.surface })
hl("PmenuKindSel", { fg = r.text, bg = menu_sel })
hl("PmenuExtra", { fg = r.textMuted, bg = r.surface })
hl("PmenuExtraSel", { fg = r.textMuted, bg = menu_sel })
hl("PmenuMatch", { fg = accent_text, bg = r.surface, bold = true })
hl("PmenuMatchSel", { fg = accent_text, bg = menu_sel, bold = true })
hl("PmenuSbar", { bg = r.terminalScrollbar })
hl("PmenuThumb", { bg = r.terminalScrollbarHover })
hl("WildMenu", { fg = r.accentForeground, bg = r.accent, bold = true })
hl("MsgArea", { fg = r.text, bg = r.canvas })
hl("MsgSeparator", { fg = r.border, bg = r.canvas })
hl("ModeMsg", { fg = r.text, bold = true })
hl("MoreMsg", { fg = accent_text })
hl("Question", { fg = accent_text })
hl("ErrorMsg", { fg = r.errorForeground, bg = r.canvas })
hl("WarningMsg", { fg = r.warningForeground, bg = r.canvas })
hl("Error", { fg = r.errorForeground, bg = r.canvas })
hl("Todo", { fg = r.warningForeground, bg = r.warningSurface, bold = true })
hl("Directory", { fg = accent_text })
hl("Title", { fg = accent_text, bold = true })
hl("Underlined", { underline = true })
hl("Ignore", { fg = r.textMuted })
hl("NonText", { fg = r.border })
hl("EndOfBuffer", { fg = r.border })
hl("Whitespace", { fg = r.border })
hl("SpecialKey", { fg = line_nr })
hl("Conceal", { fg = r.textMuted })
hl("QuickFixLine", { bg = menu_sel })
hl("StatusLine", { fg = r.text, bg = r.surface })
hl("StatusLineNC", { fg = r.textMuted, bg = r.surface })
hl("WinBar", { fg = r.text, bg = r.canvas, bold = true })
hl("WinBarNC", { fg = r.textMuted, bg = r.canvas })
hl("TabLine", { fg = r.textMuted, bg = r.surface })
hl("TabLineFill", { fg = r.textMuted, bg = r.canvas })
hl("TabLineSel", { fg = r.text, bg = r.canvas, bold = true })
hl("SnippetTabstop", { bg = match_bg })

-- Diffs and git ---------------------------------------------------------------

hl("DiffAdd", { bg = diff_add_bg })
hl("DiffChange", { bg = diff_change_bg })
hl("DiffDelete", { bg = diff_delete_bg })
hl("DiffText", { bg = diff_text_bg })
hl("Added", { fg = git_add })
hl("Changed", { fg = git_change })
hl("Removed", { fg = git_delete })

hl("GitSignsAdd", { fg = git_add, bg = r.canvas })
hl("GitSignsChange", { fg = git_change, bg = r.canvas })
hl("GitSignsDelete", { fg = git_delete, bg = r.canvas })
hl("GitSignsTopdelete", { fg = git_delete, bg = r.canvas })
hl("GitSignsChangedelete", { fg = git_change, bg = r.canvas })
hl("GitSignsUntracked", { fg = git_add, bg = r.canvas })
hl("GitSignsAddNr", { fg = git_add, bg = r.canvas })
hl("GitSignsChangeNr", { fg = git_change, bg = r.canvas })
hl("GitSignsDeleteNr", { fg = git_delete, bg = r.canvas })
hl("GitSignsTopdeleteNr", { fg = git_delete, bg = r.canvas })
hl("GitSignsChangedeleteNr", { fg = git_change, bg = r.canvas })
hl("GitSignsAddLn", { bg = diff_add_bg })
hl("GitSignsChangeLn", { bg = diff_change_bg })
hl("GitSignsDeleteLn", { bg = diff_delete_bg })
hl("GitSignsAddInline", { bg = diff_add_inline })
hl("GitSignsChangeInline", { bg = diff_change_inline })
hl("GitSignsDeleteInline", { bg = diff_delete_inline })
hl("GitSignsCurrentLineBlame", { fg = r.textMuted, italic = true })
hl("GitSignsAddPreview", { fg = git_add, bg = diff_add_bg })
hl("GitSignsDeletePreview", { fg = git_delete, bg = diff_delete_bg })
hl("GitSignsAddCul", { fg = git_add, bg = diff_add_bg })
hl("GitSignsChangeCul", { fg = git_change, bg = diff_change_bg })
hl("GitSignsDeleteCul", { fg = git_delete, bg = diff_delete_bg })
hl("GitSignsAddLnInline", { bg = diff_add_inline })
hl("GitSignsChangeLnInline", { bg = diff_change_inline })
hl("GitSignsDeleteLnInline", { bg = diff_delete_inline })
link("GitSignsAddVirtLn", "GitSignsAddLn")
link("GitSignsChangeVirtLn", "GitSignsChangeLn")
link("GitSignsDeleteVirtLn", "GitSignsDeleteLn")
link("GitSignsAddVirtLnInLine", "GitSignsAddLnInline")
link("GitSignsChangeVirtLnInLine", "GitSignsChangeLnInline")
link("GitSignsDeleteVirtLnInLine", "GitSignsDeleteLnInline")

-- Diagnostics -----------------------------------------------------------------

hl("DiagnosticError", { fg = r.errorForeground })
hl("DiagnosticWarn", { fg = r.warningForeground })
hl("DiagnosticInfo", { fg = r.updateForeground })
hl("DiagnosticHint", { fg = r.textMuted })
hl("DiagnosticOk", { fg = git_add })
hl("DiagnosticSignError", { fg = r.error, bg = r.canvas })
hl("DiagnosticSignWarn", { fg = r.warning, bg = r.canvas })
hl("DiagnosticSignInfo", { fg = r.updateForeground, bg = r.canvas })
hl("DiagnosticSignHint", { fg = r.textMuted, bg = r.canvas })
hl("DiagnosticSignOk", { fg = git_add, bg = r.canvas })
hl("DiagnosticVirtualTextError", { fg = r.errorForeground })
hl("DiagnosticVirtualTextWarn", { fg = r.warningForeground })
hl("DiagnosticVirtualTextInfo", { fg = r.updateForeground })
hl("DiagnosticVirtualTextHint", { fg = r.textMuted })
hl("DiagnosticVirtualTextOk", { fg = git_add })
hl("DiagnosticUnderlineError", { sp = r.error, undercurl = true })
hl("DiagnosticUnderlineWarn", { sp = r.warning, undercurl = true })
hl("DiagnosticUnderlineInfo", { sp = r.updateForeground, undercurl = true })
hl("DiagnosticUnderlineHint", { sp = r.textMuted, undercurl = true })
hl("DiagnosticUnderlineOk", { sp = git_add, undercurl = true })
hl("DiagnosticFloatingError", { fg = r.errorForeground, bg = r.surface })
hl("DiagnosticFloatingWarn", { fg = r.warningForeground, bg = r.surface })
hl("DiagnosticFloatingInfo", { fg = r.updateForeground, bg = r.surface })
hl("DiagnosticFloatingHint", { fg = r.textMuted, bg = r.surface })
hl("DiagnosticFloatingOk", { fg = git_add, bg = r.surface })
hl("DiagnosticDeprecated", { sp = r.error, strikethrough = true })
hl("DiagnosticUnnecessary", { fg = r.textMuted })

-- LSP -------------------------------------------------------------------------

hl("LspReferenceText", { bg = highlight_bg })
hl("LspReferenceRead", { bg = highlight_bg })
hl("LspReferenceWrite", { bg = mix(r.accent, r.canvas, light and 0.16 or 0.20) })
hl("LspReferenceTarget", { bg = highlight_bg })
hl("LspInlayHint", { fg = r.textMuted, italic = true })
hl("LspCodeLens", { fg = r.textMuted, italic = true })
hl("LspCodeLensSeparator", { fg = r.border })
hl("LspSignatureActiveParameter", { fg = r.text, bg = menu_sel, bold = true })
hl("LspInfoTitle", { fg = r.text, bold = true })
hl("LspInfoList", { fg = accent_text })
hl("LspInfoFiletype", { fg = s.keyword })
hl("LspInfoTip", { fg = r.textMuted })
hl("InlineBlame", { fg = r.textMuted, italic = true })

-- Completion menu (blink.cmp) -------------------------------------------------

hl("BlinkCmpMenu", { fg = r.text, bg = r.surface })
hl("BlinkCmpMenuBorder", { fg = float_border, bg = r.surface })
hl("BlinkCmpMenuSelection", { bg = menu_sel, fg = r.text })
hl("BlinkCmpScrollBarThumb", { bg = r.terminalScrollbarHover })
hl("BlinkCmpScrollBarGutter", { bg = r.terminalScrollbar })
hl("BlinkCmpLabel", { fg = r.text })
hl("BlinkCmpLabelDeprecated", { fg = r.textMuted, strikethrough = true })
hl("BlinkCmpLabelMatch", { fg = accent_text, bold = true })
hl("BlinkCmpLabelDetail", { fg = r.textMuted })
hl("BlinkCmpLabelDescription", { fg = r.textMuted })
hl("BlinkCmpKind", { fg = r.textMuted })
hl("BlinkCmpSource", { fg = r.textMuted })
hl("BlinkCmpGhostText", { fg = r.textMuted })
hl("BlinkCmpCursorLine", { fg = r.text, bg = menu_sel })
hl("BlinkCmpDoc", { fg = r.text, bg = r.surface })
hl("BlinkCmpDocBorder", { fg = float_border, bg = r.surface })
hl("BlinkCmpDocSeparator", { fg = r.border, bg = r.surface })
hl("BlinkCmpDocCursorLine", { bg = cursorline_bg })
hl("BlinkCmpSignatureHelp", { fg = r.text, bg = r.surface })
hl("BlinkCmpSignatureHelpBorder", { fg = float_border, bg = r.surface })
hl("BlinkCmpSignatureHelpActiveParameter", { fg = r.text, bg = menu_sel, bold = true })

local kind_colors = {
	Text = r.text,
	Method = s["function"],
	Function = s["function"],
	Constructor = s["function"],
	Field = s.variable,
	Variable = s.variable,
	Class = s.type,
	Interface = s.type,
	Module = s.namespace,
	Property = s.variable,
	Unit = s.constant,
	Value = s.constant,
	Enum = s.type,
	Keyword = s.keyword,
	Snippet = s.keyword,
	Color = s.constant,
	File = r.textMuted,
	Reference = r.textMuted,
	Folder = r.textMuted,
	EnumMember = s.constant,
	Constant = s.constant,
	Struct = s.type,
	Event = s["function"],
	Operator = s.operator,
	TypeParameter = s.type,
}
for kind, color in pairs(kind_colors) do
	hl("BlinkCmpKind" .. kind, { fg = color })
end

-- Syntax (treesitter) ---------------------------------------------------------

local function ts(name, color, extra)
	hl("@" .. name, vim.tbl_extend("force", { fg = color }, extra or {}))
end

ts("comment", s.comment)
ts("comment.documentation", s.comment)
ts("comment.error", r.errorForeground)
ts("comment.warning", r.warningForeground)
ts("comment.todo", accent_text, { bold = true })
ts("comment.note", r.updateForeground)
ts("comment.info", r.updateForeground)
ts("comment.hint", r.textMuted)

ts("constant", s.constant)
ts("constant.builtin", s.number)
ts("constant.macro", s.constant)

ts("string", s.string)
ts("string.documentation", s.string)
ts("string.escape", s.escape)
ts("string.regexp", s.regexp)
ts("string.special", s.string)
ts("string.special.symbol", s.string)
ts("string.special.path", s.string)
ts("string.special.url", s.keyword, { underline = true })
ts("character", s.string)
ts("boolean", s.number)
ts("number", s.number)
ts("number.float", s.number)
ts("float", s.number)

ts("keyword", s.keyword)
ts("keyword.coroutine", s.keyword, { italic = true })
ts("keyword.function", s.keyword)
ts("keyword.operator", s.operator)
ts("keyword.import", s["function"])
ts("keyword.return", s.keyword)
ts("keyword.type", s.keyword)
ts("keyword.modifier", s.keyword)
ts("keyword.repeat", s.keyword)
ts("keyword.conditional", s.keyword)
ts("keyword.exception", s.keyword)
ts("keyword.debug", s.keyword)
ts("keyword.directive", s.decorator)
ts("keyword.directive.define", s.decorator)
ts("operator", s.operator)
ts("punctuation.delimiter", s.punctuation)
ts("punctuation.bracket", s.punctuation)
ts("punctuation.special", s.keyword)

ts("variable", s.variable)
ts("variable.builtin", s.namespace)
ts("variable.parameter", s.parameter)
ts("variable.member", s.variable)
ts("field", s.variable)
ts("property", s.variable)
ts("label", s.namespace)
ts("module", s.namespace)
ts("module.builtin", s.namespace)
ts("namespace", s.namespace)
ts("type", s.type)
ts("type.builtin", s.type)
ts("type.definition", s.type)
ts("type.qualifier", s.keyword)
ts("storageclass", s.keyword)
ts("attribute", s.decorator)
ts("attribute.builtin", s.decorator)
ts("constructor", s.type)
ts("function", s["function"])
ts("function.builtin", s["function"])
ts("function.call", s["function"])
ts("function.macro", s["function"])
ts("function.method", s["function"])
ts("function.method.call", s["function"])
ts("method", s["function"])
ts("method.call", s["function"])
ts("include", s["function"])
ts("define", s["function"])
ts("preproc", s.keyword)
ts("macro", s["function"])
ts("debug", s.keyword)

ts("tag", s.tag)
ts("tag.builtin", s.tag)
ts("tag.attribute", s.attribute)
ts("tag.delimiter", s.punctuation)

ts("markup.heading", s.tag, { bold = true })
for level = 1, 6 do
	ts("markup.heading." .. level, s.tag, { bold = true })
end
ts("markup.quote", s.comment, { italic = true })
ts("markup.math", s.number)
ts("markup.link", s.keyword, { underline = true })
ts("markup.link.label", s["function"])
ts("markup.link.url", s.keyword, { underline = true })
ts("markup.raw", s.string)
ts("markup.raw.block", s.string)
ts("markup.raw.markdown_inline", s.string)
ts("markup.list", s.tag)
ts("markup.list.checked", s.string)
ts("markup.list.unchecked", s.comment)
ts("markup.strong", s.constant, { bold = true })
ts("markup.italic", s.keyword, { italic = true })
ts("markup.strikethrough", s.comment, { strikethrough = true })
hl("@markup.underline", { underline = true })
ts("diff.plus", git_add)
ts("diff.minus", git_delete)
ts("diff.delta", git_change)
ts("conceal", r.textMuted)
ts("error", r.errorForeground)
ts("warning", r.warningForeground)

ts("text.literal", s.string)
ts("text.title", s.tag, { bold = true })
ts("text.uri", s.keyword, { underline = true })
ts("text.todo", accent_text, { bold = true })
ts("text.note", r.updateForeground)
ts("text.warning", r.warningForeground)
ts("text.danger", r.errorForeground)
ts("text.quote", s.comment, { italic = true })
ts("text.reference", s["function"])

-- Legacy syntax groups --------------------------------------------------------

hl("Comment", { fg = s.comment })
hl("Constant", { fg = s.constant })
hl("String", { fg = s.string })
hl("Character", { fg = s.string })
hl("Number", { fg = s.number })
hl("Boolean", { fg = s.number })
hl("Float", { fg = s.number })
hl("Identifier", { fg = s.variable })
hl("Function", { fg = s["function"] })
hl("Statement", { fg = s.keyword })
hl("Conditional", { fg = s.keyword })
hl("Repeat", { fg = s.keyword })
hl("Label", { fg = s.namespace })
hl("Operator", { fg = s.operator })
hl("Keyword", { fg = s.keyword })
hl("Exception", { fg = s.keyword })
hl("PreProc", { fg = s.keyword })
hl("Include", { fg = s["function"] })
hl("Define", { fg = s["function"] })
hl("Macro", { fg = s["function"] })
hl("PreCondit", { fg = s.keyword })
hl("Type", { fg = s.type })
hl("StorageClass", { fg = s.keyword })
hl("Structure", { fg = s.type })
hl("Typedef", { fg = s.type })
hl("Special", { fg = s.constant })
hl("SpecialChar", { fg = s.escape })
hl("Tag", { fg = s.tag })
hl("Delimiter", { fg = s.punctuation })
hl("SpecialComment", { fg = s.comment })
hl("Debug", { fg = s.keyword })

-- Statusline (lualine uses its own theme table; these cover bubbles/fallbacks) -

hl("LualineNormal", { fg = r.text, bg = r.surface })
hl("LualineInsert", { fg = r.canvas, bg = s.string })
hl("LualineVisual", { fg = r.canvas, bg = s.type })

-- Bufferline ------------------------------------------------------------------

hl("BufferLineFill", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineBackground", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineBuffer", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineBufferSelected", { fg = r.text, bg = r.surface, bold = true, underline = true, sp = r.accent })
hl("BufferLineBufferVisible", { fg = mix(r.text, r.canvas, 0.72), bg = r.canvas })
hl("BufferLineCloseButton", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineCloseButtonSelected", { fg = r.text, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineCloseButtonVisible", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineModified", { fg = accent_text, bg = r.canvas })
hl("BufferLineModifiedSelected", { fg = accent_text, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineModifiedVisible", { fg = accent_text, bg = r.canvas })
hl("BufferLineSeparator", { fg = r.border, bg = r.canvas })
hl("BufferLineSeparatorSelected", { fg = r.border, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineSeparatorVisible", { fg = r.border, bg = r.canvas })
hl("BufferLineIndicatorSelected", { fg = r.accent, bg = r.surface, sp = r.accent })
hl("BufferLineIndicatorVisible", { fg = r.accent, bg = r.canvas })
hl("BufferLineOffset", { fg = r.textMuted, bg = r.canvas, bold = true })
hl("BufferLineOffsetSeparator", { fg = r.border, bg = r.canvas })
hl("BufferLineTruncMarker", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineTab", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineTabSelected", { fg = r.text, bg = r.surface, bold = true, underline = true, sp = r.accent })
hl("BufferLineTabClose", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineTabSeparator", { fg = r.border, bg = r.canvas })
hl("BufferLineTabSeparatorSelected", { fg = r.border, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineGroupSeparator", { fg = r.border, bg = r.canvas })
hl("BufferLineGroupLabel", { fg = r.text, bg = r.border, bold = true })
hl("BufferLineNumbersVisible", { fg = mix(r.text, r.canvas, 0.72), bg = r.canvas })
hl("BufferLineNumbers", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineNumbersSelected", { fg = r.text, bg = r.surface, bold = true, underline = true, sp = r.accent })
hl("BufferLineDiagnostic", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineDiagnosticVisible", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineDiagnosticSelected", { fg = r.text, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineError", { fg = r.errorForeground, bg = r.canvas })
hl("BufferLineErrorVisible", { fg = r.errorForeground, bg = r.canvas })
hl("BufferLineErrorSelected", { fg = r.errorForeground, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineErrorDiagnostic", { fg = r.error, bg = r.canvas })
hl("BufferLineErrorDiagnosticVisible", { fg = r.error, bg = r.canvas })
hl("BufferLineErrorDiagnosticSelected", { fg = r.error, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineWarning", { fg = r.warningForeground, bg = r.canvas })
hl("BufferLineWarningVisible", { fg = r.warningForeground, bg = r.canvas })
hl("BufferLineWarningSelected", { fg = r.warningForeground, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineWarningDiagnostic", { fg = r.warning, bg = r.canvas })
hl("BufferLineWarningDiagnosticVisible", { fg = r.warning, bg = r.canvas })
hl("BufferLineWarningDiagnosticSelected", { fg = r.warning, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineInfo", { fg = r.updateForeground, bg = r.canvas })
hl("BufferLineInfoVisible", { fg = r.updateForeground, bg = r.canvas })
hl("BufferLineInfoSelected", { fg = r.updateForeground, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineInfoDiagnostic", { fg = r.updateForeground, bg = r.canvas })
hl("BufferLineInfoDiagnosticVisible", { fg = r.updateForeground, bg = r.canvas })
hl("BufferLineInfoDiagnosticSelected", { fg = r.updateForeground, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineHint", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineHintVisible", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineHintSelected", { fg = r.textMuted, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLineHintDiagnostic", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineHintDiagnosticVisible", { fg = r.textMuted, bg = r.canvas })
hl("BufferLineHintDiagnosticSelected", { fg = r.textMuted, bg = r.surface, underline = true, sp = r.accent })
hl("BufferLinePick", { fg = s.keyword, bg = r.canvas, bold = true })
hl("BufferLinePickVisible", { fg = s.keyword, bg = r.canvas, bold = true })
hl("BufferLinePickSelected", { fg = s.keyword, bg = r.surface, bold = true, underline = true, sp = r.accent })
hl("BufferLineDuplicate", { fg = r.textMuted, bg = r.canvas, italic = true })
hl("BufferLineDuplicateSelected", { fg = r.textMuted, bg = r.surface, italic = true })
hl("BufferLineDuplicateVisible", { fg = r.textMuted, bg = r.canvas, italic = true })

-- Which-key -------------------------------------------------------------------

hl("WhichKey", { fg = s.keyword })
hl("WhichKeyGroup", { fg = r.text, bold = true })
hl("WhichKeyDesc", { fg = r.text })
hl("WhichKeySeparator", { fg = r.textMuted })
hl("WhichKeyFloat", { bg = r.surface })
hl("WhichKeyBorder", { fg = float_border, bg = r.surface })
hl("WhichKeyNormal", { bg = r.surface })
hl("WhichKeyTitle", { fg = r.textMuted, bg = r.surface, bold = true })
hl("WhichKeyValue", { fg = r.textMuted })
hl("WhichKeyIcon", { fg = accent_text })
hl("WhichKeyIconAzure", { fg = s.number })
hl("WhichKeyIconBlue", { fg = accent_text })
hl("WhichKeyIconCyan", { fg = s.decorator })
hl("WhichKeyIconGreen", { fg = s.string })
hl("WhichKeyIconGrey", { fg = r.textMuted })
hl("WhichKeyIconOrange", { fg = s.tag })
hl("WhichKeyIconPurple", { fg = s["function"] })
hl("WhichKeyIconRed", { fg = s.keyword })
hl("WhichKeyIconYellow", { fg = s.constant })

-- Icons -----------------------------------------------------------------------

hl("MiniIconsAzure", { fg = s.number })
hl("MiniIconsBlue", { fg = accent_text })
hl("MiniIconsCyan", { fg = s.decorator })
hl("MiniIconsGreen", { fg = s.string })
hl("MiniIconsGrey", { fg = r.textMuted })
hl("MiniIconsOrange", { fg = s.tag })
hl("MiniIconsPurple", { fg = s["function"] })
hl("MiniIconsRed", { fg = s.keyword })
hl("MiniIconsYellow", { fg = s.constant })

-- Todo comments ---------------------------------------------------------------

local todo_colors = {
	TODO = accent_text,
	FIX = r.errorForeground,
	HACK = s.keyword,
	WARN = r.warningForeground,
	NOTE = r.updateForeground,
	TEST = s["function"],
	PERF = s.constant,
}
for tag, color in pairs(todo_colors) do
	hl("TodoFg" .. tag, { fg = color })
	hl("TodoBg" .. tag, { fg = color, bg = mix(color, r.canvas, 0.14), bold = true })
	hl("TodoSign" .. tag, { fg = color, bg = r.canvas })
end

-- Snacks (picker, explorer, dashboard, notifier, indent, input) ---------------

local indent_color = light and "#e4e4e7" or "#1e1e1e"
local indent_scope = mix(r.accent, r.canvas, light and 0.35 or 0.55)
local indent_chunk = mix(r.accent, r.canvas, light and 0.45 or 0.70)

hl("SnacksIndent", { fg = indent_color })
hl("SnacksIndentScope", { fg = indent_scope })
hl("SnacksIndentChunk", { fg = indent_chunk })
hl("SnacksIndentBlank", { fg = indent_color })

hl("SnacksPicker", { fg = r.text, bg = r.surface })
hl("SnacksPickerBorder", { fg = float_border, bg = r.surface })
hl("SnacksPickerTitle", { fg = r.text, bg = r.surface, bold = true })
hl("SnacksPickerFooter", { fg = r.textMuted, bg = r.surface })
hl("SnacksPickerBox", { fg = r.text, bg = r.surface })
hl("SnacksPickerBoxBorder", { fg = float_border, bg = r.surface })
hl("SnacksPickerBoxTitle", { fg = r.text, bg = r.surface, bold = true })
hl("SnacksPickerBoxCursorLine", { bg = menu_sel })
hl("SnacksPickerList", { fg = r.text, bg = r.surface })
hl("SnacksPickerListBorder", { fg = float_border, bg = r.surface })
hl("SnacksPickerListTitle", { fg = r.textMuted, bg = r.surface, bold = true })
hl("SnacksPickerListFooter", { fg = r.textMuted, bg = r.surface })
hl("SnacksPickerListCursorLine", { fg = r.text, bg = menu_sel })
hl("SnacksPickerListPipe", { fg = r.border, bg = r.surface })
hl("SnacksPickerInput", { fg = r.text, bg = r.surface })
hl("SnacksPickerInputBorder", { fg = r.accent, bg = r.surface })
hl("SnacksPickerInputTitle", { fg = r.textMuted, bg = r.surface, bold = true })
hl("SnacksPickerInputSearch", { fg = accent_text, bg = r.surface })
hl("SnacksPickerPrompt", { fg = accent_text, bg = r.surface })
hl("SnacksPickerPreview", { fg = r.text, bg = r.canvas })
hl("SnacksPickerPreviewBorder", { fg = float_border, bg = r.canvas })
hl("SnacksPickerPreviewTitle", { fg = r.textMuted, bg = r.canvas, bold = true })
hl("SnacksPickerPreviewFooter", { fg = r.textMuted, bg = r.canvas })
hl("SnacksPickerPreviewCursorLine", { bg = cursorline_bg })
hl("SnacksPickerMatch", { fg = accent_text, bold = true })
hl("SnacksPickerSearch", { fg = accent_text, bold = true })
hl("SnacksPickerPathHidden", { fg = r.textMuted })
hl("SnacksPickerPathIgnored", { fg = r.textMuted })
hl("SnacksPickerDir", { fg = r.textMuted })
hl("SnacksPickerDirectory", { fg = accent_text })
hl("SnacksPickerFile", { fg = r.text })
hl("SnacksPickerRow", { fg = r.text })
hl("SnacksPickerIdx", { fg = r.textMuted })
hl("SnacksPickerDesc", { fg = r.textMuted })
hl("SnacksPickerComment", { fg = s.comment })
hl("SnacksPickerLink", { fg = s.string })
hl("SnacksPickerLinkBroken", { fg = r.errorForeground })
hl("SnacksPickerSpecial", { fg = s.constant })
hl("SnacksPickerLabel", { fg = s.constant })
hl("SnacksPickerTotals", { fg = r.textMuted })
hl("SnacksPickerDimmed", { fg = r.textMuted })
hl("SnacksPickerSelected", { fg = s.number })
hl("SnacksPickerUnselected", { fg = r.textMuted })
hl("SnacksPickerCmd", { fg = s["function"] })
hl("SnacksPickerCmdBuiltin", { fg = s.type })
hl("SnacksPickerSpinner", { fg = accent_text })
hl("SnacksPickerTree", { fg = line_nr })
hl("SnacksPickerCode", { fg = s.string })
hl("SnacksPickerRule", { fg = s.keyword })
hl("SnacksPickerDelim", { fg = s.punctuation })
hl("SnacksPickerBold", { bold = true })
hl("SnacksPickerItalic", { italic = true })
hl("SnacksPickerToggle", { fg = r.updateForeground })
hl("SnacksPickerBufNr", { fg = s.number })
hl("SnacksPickerBufFlags", { fg = r.textMuted })
hl("SnacksPickerBufType", { fg = s["function"] })
hl("SnacksPickerFileType", { fg = r.textMuted })
hl("SnacksPickerKeymapMode", { fg = s.number })
hl("SnacksPickerKeymapLhs", { fg = s["function"] })
hl("SnacksPickerKeymapRhs", { fg = r.textMuted })
hl("SnacksPickerRegister", { fg = s.number })
hl("SnacksPickerGitBranch", { fg = accent_text })
hl("SnacksPickerGitBranchCurrent", { fg = s.number })
hl("SnacksPickerGitCommit", { fg = s.constant })
hl("SnacksPickerGitDate", { fg = r.textMuted })
hl("SnacksPickerGitAuthor", { fg = s.constant })
hl("SnacksPickerGitType", { fg = accent_text })
hl("SnacksPickerGitScope", { fg = r.textMuted, italic = true })
hl("SnacksPickerGitStatus", { fg = r.textMuted })
hl("SnacksPickerGitStatusAdded", { fg = git_add })
hl("SnacksPickerGitStatusModified", { fg = git_change })
hl("SnacksPickerGitStatusDeleted", { fg = git_delete })
hl("SnacksPickerGitStatusRenamed", { fg = git_change })
hl("SnacksPickerGitStatusCopied", { fg = git_change })
hl("SnacksPickerGitStatusUntracked", { fg = git_add })
hl("SnacksPickerGitStatusIgnored", { fg = r.textMuted })
hl("SnacksPickerGitStatusStaged", { fg = git_add })
hl("SnacksPickerGitStatusUnmerged", { fg = r.errorForeground })
hl("SnacksPickerDiagnosticCode", { fg = s.constant })
hl("SnacksPickerDiagnosticSource", { fg = r.textMuted })
hl("SnacksPickerLspEnabled", { fg = s.constant })
hl("SnacksPickerLspDisabled", { fg = r.warningForeground })
hl("SnacksPickerLspAttached", { fg = r.warningForeground })
hl("SnacksPickerLspAttachedBuf", { fg = r.updateForeground })
hl("SnacksPickerLspUnavailable", { fg = r.errorForeground })
hl("SnacksPickerIcon", { fg = accent_text })
hl("SnacksPickerIconSource", { fg = s.constant })
hl("SnacksPickerIconName", { fg = s.keyword })
hl("SnacksPickerIconCategory", { fg = s.namespace })

local picker_kind_colors = {
	Array = s.punctuation,
	Boolean = s.number,
	Class = s.type,
	Constant = s.constant,
	Constructor = s.type,
	Enum = s.type,
	EnumMember = s.constant,
	Event = s["function"],
	Field = s.variable,
	File = r.text,
	["function"] = s["function"],
	Interface = s.type,
	Key = s.keyword,
	Method = s["function"],
	Module = s.namespace,
	Namespace = s.namespace,
	Null = s.number,
	Number = s.number,
	Object = s.constant,
	Operator = s.operator,
	Package = s.namespace,
	Property = s.variable,
	String = s.string,
	Struct = s.type,
	TypeParameter = s.type,
	Variable = s.variable,
}
for kind, color in pairs(picker_kind_colors) do
	hl("SnacksPickerIcon" .. kind, { fg = color })
end

hl("SnacksExplorer", { fg = r.sidebarForeground, bg = r.sidebar })
hl("SnacksExplorerTitle", { fg = r.sidebarMutedForeground, bg = r.sidebar, bold = true })
hl("SnacksExplorerBorder", { fg = r.sidebarBorder, bg = r.sidebar })
hl("SnacksExplorerFooter", { fg = r.sidebarMutedForeground, bg = r.sidebar })
hl("SnacksExplorerCursorLine", { fg = r.sidebarForeground, bg = menu_sel })
hl("SnacksExplorerDir", { fg = r.sidebarForeground })
hl("SnacksExplorerFile", { fg = r.sidebarForeground })
hl("SnacksExplorerHidden", { fg = r.sidebarMutedForeground })
hl("SnacksExplorerIgnored", { fg = r.sidebarMutedForeground })

hl("SnacksDashboardNormal", { fg = r.text, bg = r.canvas })
hl("SnacksDashboardHeader", { fg = accent_text, bold = true })
hl("SnacksDashboardIcon", { fg = accent_text })
hl("SnacksDashboardKey", { fg = accent_text })
hl("SnacksDashboardDesc", { fg = r.text })
hl("SnacksDashboardDir", { fg = r.textMuted })
hl("SnacksDashboardFile", { fg = r.text })
hl("SnacksDashboardTitle", { fg = r.text, bold = true })
hl("SnacksDashboardFooter", { fg = r.textMuted })
hl("SnacksDashboardSpecial", { fg = s.keyword })
hl("SnacksDashboardTerminal", { fg = r.text })

local notifier_title = {
	Info = accent_text,
	Warn = r.warningForeground,
	Error = r.errorForeground,
	Debug = r.textMuted,
	Trace = r.textMuted,
}
for level, color in pairs(notifier_title) do
	hl("SnacksNotifier" .. level, { fg = r.text, bg = r.surface })
	hl("SnacksNotifier" .. level .. "Title", { fg = color, bg = r.surface, bold = true })
	hl("SnacksNotifier" .. level .. "Footer", { fg = r.textMuted, bg = r.surface })
	hl("SnacksNotifierBorder" .. level, { fg = float_border, bg = r.surface })
	hl("SnacksNotifierIcon" .. level, { fg = color, bg = r.surface })
end
hl("SnacksNotifierFooter", { fg = r.textMuted, bg = r.surface })
hl("SnacksNotifierBorder", { fg = float_border, bg = r.surface })
hl("SnacksNotifierHistory", { fg = r.text, bg = r.surface })
hl("SnacksNotifierHistoryTitle", { fg = r.text, bg = r.surface, bold = true })
hl("SnacksNotifierMinimal", { fg = r.text, bg = r.surface })

hl("SnacksInputNormal", { fg = r.text, bg = r.surface })
hl("SnacksInputBorder", { fg = float_border, bg = r.surface })
hl("SnacksInputTitle", { fg = r.textMuted, bg = r.surface, bold = true })
hl("SnacksInputIcon", { fg = accent_text, bg = r.surface })
hl("SnacksInputPrompt", { fg = accent_text, bg = r.surface })
hl("SnacksInputValue", { fg = r.text, bg = r.surface })
hl("SnacksInputPlaceholder", { fg = r.placeholder, bg = r.surface })
hl("SnacksInputCursor", { fg = r.canvas, bg = r.terminalCursor })

hl("SnacksTerminal", { fg = r.text, bg = r.canvas })
hl("SnacksTerminalDesc", { fg = r.textMuted, bg = r.canvas })
hl("SnacksTerminalTitle", { fg = r.text, bg = r.canvas, bold = true })
hl("SnacksTerminalBorder", { fg = float_border, bg = r.canvas })

-- Noice -----------------------------------------------------------------------

hl("NoiceCmdline", { fg = r.text, bg = r.surface })
hl("NoiceCmdlinePrompt", { fg = accent_text, bg = r.surface })
hl("NoiceCmdlinePopup", { fg = r.text, bg = r.surface })
hl("NoiceCmdlinePopupBorder", { fg = r.accent, bg = r.surface })
hl("NoiceCmdlinePopupTitle", { fg = accent_text, bg = r.surface, bold = true })
for _, kind in ipairs({ "Cmdline", "Search", "Filter", "Lua", "Help", "Calculator", "Input" }) do
	hl("NoiceCmdlineIcon" .. kind, { fg = accent_text, bg = r.surface })
	hl("NoiceCmdlinePopupBorder" .. kind, { fg = r.accent, bg = r.surface })
	hl("NoiceCmdlinePopupTitle" .. kind, { fg = accent_text, bg = r.surface, bold = true })
end
hl("NoiceConfirm", { fg = r.text, bg = r.surface })
hl("NoiceConfirmBorder", { fg = r.accent, bg = r.surface })
hl("NoicePopup", { fg = r.text, bg = r.surface })
hl("NoicePopupBorder", { fg = float_border, bg = r.surface })
hl("NoicePopupmenu", { fg = r.text, bg = r.surface })
hl("NoicePopupmenuBorder", { fg = float_border, bg = r.surface })
hl("NoicePopupmenuMatch", { fg = accent_text, bold = true })
hl("NoicePopupmenuSelected", { fg = r.text, bg = menu_sel })
hl("NoiceSplit", { fg = r.text, bg = r.surface })
hl("NoiceSplitBorder", { fg = float_border, bg = r.surface })
hl("NoiceMini", { fg = r.textMuted, bg = r.surface })
hl("NoiceVirtualText", { fg = accent_text })
hl("NoiceCursor", { fg = r.canvas, bg = r.terminalCursor })
hl("NoiceScrollbar", { bg = r.terminalScrollbar })
hl("NoiceScrollbarThumb", { bg = r.terminalScrollbarHover })
hl("NoiceLspProgressSpinner", { fg = accent_text })
hl("NoiceLspProgressTitle", { fg = r.textMuted })
hl("NoiceLspProgressClient", { fg = r.text })
hl("NoiceFormatProgressDone", { fg = r.accent, bg = r.accent })
hl("NoiceFormatProgressTodo", { fg = r.border, bg = r.border })
hl("NoiceFormatLevelInfo", { fg = r.updateForeground })
hl("NoiceFormatLevelWarn", { fg = r.warningForeground })
hl("NoiceFormatLevelError", { fg = r.errorForeground })
hl("NoiceFormatLevelDebug", { fg = r.textMuted })
hl("NoiceFormatLevelTrace", { fg = r.textMuted })
hl("NoiceFormatTitle", { fg = r.text, bold = true })
hl("NoiceFormatDate", { fg = r.textMuted })
hl("NoiceFormatEvent", { fg = r.textMuted })
hl("NoiceFormatKind", { fg = r.textMuted })
hl("NoiceCompletionItemKindDefault", { fg = s.constant })
hl("NoiceCompletionItemWord", { fg = r.text })
hl("NoiceCompletionItemMenu", { fg = r.textMuted })

-- Flash -----------------------------------------------------------------------

hl("FlashBackdrop", { fg = mix(r.text, r.canvas, 0.35) })
hl("FlashMatch", { fg = r.text, bg = menu_sel })
hl("FlashCurrent", { fg = r.searchMatchActiveForeground, bg = r.searchMatchActiveBackground, bold = true })
hl("FlashLabel", { fg = r.accentForeground, bg = r.accent, bold = true })
hl("FlashPrompt", { fg = r.text, bg = r.surface })
hl("FlashPromptIcon", { fg = accent_text, bg = r.surface })
hl("FlashCursor", { fg = r.canvas, bg = r.terminalCursor })

-- Grug FAR (search & replace) -------------------------------------------------

hl("GrugFarResultsChangeIndicator", { fg = git_delete, bg = "NONE" })
hl("GrugFarResultsRemoveIndicator", { fg = git_delete, bg = "NONE" })
hl("GrugFarResultsAddIndicator", { fg = git_add, bg = "NONE" })
hl("GrugFarResultsMatch", { fg = r.searchMatchForeground, bg = r.searchMatchBackground })
hl("GrugFarResultsMatchAdded", { fg = r.text, bg = diff_add_bg })
hl("GrugFarResultsMatchRemoved", { fg = r.text, bg = diff_delete_bg })
hl("GrugFarCurrentMatch", { fg = r.searchMatchActiveForeground, bg = r.searchMatchActiveBackground, bold = true })
hl("GrugFarResultsPath", { fg = accent_text, underline = false })
hl("GrugFarInputLabel", { fg = accent_text, bold = true })
hl("GrugFarInputPlaceholder", { fg = r.placeholder })
hl("GrugFarHelpHeader", { fg = r.text, bold = true })
hl("GrugFarHelpHeaderKey", { fg = accent_text })
hl("GrugFarHelpWinHeader", { fg = r.text, bold = true })
hl("GrugFarHelpWinActionPrefix", { fg = accent_text, bold = true })
hl("GrugFarHelpWinActionKey", { fg = s.keyword })
hl("GrugFarHelpWinActionDescription", { fg = r.text })

-- OpenCode --------------------------------------------------------------------

hl("OpenCodeWinBar", { fg = accent_text, bg = r.canvas, bold = true })
hl("OpenCodeWinBarTitle", { fg = r.textMuted, bg = r.canvas })
hl("OpenCodeWinBarStatus", { fg = r.warningForeground, bg = r.canvas, bold = true })
hl("OpenCodeWinBarMeta", { fg = r.textMuted, bg = r.canvas })
hl("OpenCodePaletteIcon", { fg = accent_text })
hl("OpenCodePaletteLabel", { fg = r.text, bold = true })
hl("OpenCodePaletteDesc", { fg = r.textMuted })
hl("OpenCodeReference", { bg = mix(r.accent, r.canvas, light and 0.14 or 0.18) })
hl("OpenCodeMuted", { fg = r.textMuted })
hl("OpenCodeTime", { fg = r.textMuted })
hl("OpenCodeInlineCode", { fg = r.text, bg = mix(r.text, r.canvas, light and 0.06 or 0.08) })
hl("OpenCodeMarkdownBold", { fg = r.text, bold = true })
hl("OpenCodeMarkdownItalic", { fg = r.text, italic = true })
hl("OpenCodeMarkdownStrike", { fg = r.textMuted, strikethrough = true })
hl("OpenCodeMarkdownLink", { fg = accent_text, underline = true })
hl("OpenCodeMarkdownHeading", { fg = r.text, bold = true })
hl("OpenCodeMarkdownBullet", { fg = accent_text })
hl("OpenCodeMarkdownQuote", { fg = r.textMuted, italic = true })
hl("OpenCodeDivider", { fg = r.border })
hl("OpenCodeCodeBlock", { fg = r.codeForeground, bg = r.codeBackground })
hl("OpenCodeCodeBorder", { fg = mix(r.text, r.border, 0.28) })
hl("OpenCodeCodeLang", { fg = r.textMuted, italic = true })
hl("OpenCodeTableBorder", { fg = mix(r.text, r.border, 0.28) })
hl("OpenCodeTableHeader", { fg = r.text, bold = true })
hl("OpenCodeUserBlock", { fg = r.messageForeground, bg = r.messageSurface })
hl("OpenCodeUserLabel", { fg = accent_text, bold = true })
hl("OpenCodeAttachment", { fg = r.updateForeground, italic = true })
hl("OpenCodeAssistantLabel", { fg = r.text, bold = true })
hl("OpenCodeReasoning", { fg = r.textMuted, italic = true })
hl("OpenCodeReasoningLabel", { fg = r.textMuted, italic = true })
hl("OpenCodeToolDone", { fg = git_add })
hl("OpenCodeToolError", { fg = r.errorForeground })
hl("OpenCodeToolErrorText", { fg = r.errorForeground })
hl("OpenCodeToolRunning", { fg = r.warningForeground })
hl("OpenCodeToolName", { fg = r.text, bold = true })
hl("OpenCodeToolSummary", { fg = r.textMuted })
hl("OpenCodeToolOutput", { fg = r.text })
hl("OpenCodeDiffFile", { fg = r.text, bg = r.surface, bold = true })
hl("OpenCodeDiffHunk", { fg = accent_text, bg = mix(r.accent, r.canvas, light and 0.08 or 0.10) })
hl("OpenCodeDiffAdd", { fg = r.text, bg = diff_add_bg })
hl("OpenCodeDiffDelete", { fg = r.text, bg = diff_delete_bg })
hl("OpenCodePermissionTitle", { fg = r.warningForeground, bold = true })
hl("OpenCodePermissionAction", { fg = r.warningForeground, bold = true })
hl("OpenCodePermissionMeta", { fg = r.textMuted })
hl("OpenCodePermissionAllow", { fg = accent_text, bold = true })
hl("OpenCodePermissionReject", { fg = r.errorForeground, bold = true })
hl("OpenCodeComposer", { fg = r.text, bg = r.surface })
hl("OpenCodeComposerBorder", { fg = accent_text, bg = r.surface })
hl("OpenCodeComposerTitle", { fg = accent_text, bg = r.surface, bold = true })
hl("OpenCodeComposerMeta", { fg = r.textMuted, bg = r.surface })

-- Dashboard -------------------------------------------------------------------

hl("SnacksDashboardNormal", { fg = r.text, bg = r.canvas })
hl("MistDashSurface", { fg = r.text, bg = r.surface })
hl("MistDashBorder", { fg = mix(r.text, r.border, 0.12), bg = r.surface })
hl("MistDashTitle", { fg = r.text, bg = r.surface, bold = true })
hl("MistDashLabel", { fg = r.text, bg = r.surface })
hl("MistDashMuted", { fg = r.textMuted, bg = r.surface })
hl("MistDashIcon", { fg = r.textMuted, bg = r.surface })
hl("MistDashAccent", { fg = accent_text, bg = r.surface, bold = true })
hl("MistDashAccentBar", { fg = r.accent, bg = r.surface, bold = true })
hl("MistDashKey", { fg = accent_text, bg = mix(r.accent, r.surface, light and 0.12 or 0.16), bold = true })
hl("MistDashGreen", { fg = git_add, bg = r.surface })
hl("MistDashBlue", { fg = r.updateForeground, bg = r.surface })
hl("MistDashWarning", { fg = r.warningForeground, bg = r.surface })
hl("MistDashError", { fg = r.errorForeground, bg = r.surface })
hl("MistDashFooter", { fg = r.textMuted, bg = r.canvas })
hl("MistDashFooterAccent", { fg = accent_text, bg = r.canvas })

-- Project selector -------------------------------------------------------------

hl("ProjectSelectorIconCurrent", { fg = accent_text })
hl("ProjectSelectorIconProject", { fg = r.textMuted })
hl("ProjectSelectorCurrentName", { fg = accent_text, bold = true })
hl("ProjectSelectorName", { fg = r.text })
hl("ProjectSelectorPath", { fg = r.textMuted })
hl("ProjectSelectorBrowse", { fg = r.text })

-- Branch selector -------------------------------------------------------------

hl("BranchSelectorIconCurrent", { fg = accent_text })
hl("BranchSelectorIconRecent", { fg = r.updateForeground })
hl("BranchSelectorIconLocal", { fg = r.textMuted })
hl("BranchSelectorIconRemote", { fg = r.textMuted })
hl("BranchSelectorCurrentName", { fg = accent_text, bold = true })
hl("BranchSelectorRecentName", { fg = r.text })
hl("BranchSelectorBranch", { fg = r.text })
hl("BranchSelectorRemoteName", { fg = r.textMuted })
hl("BranchSelectorSynced", { fg = git_add })
hl("BranchSelectorAhead", { fg = r.updateForeground })
hl("BranchSelectorBehind", { fg = r.warningForeground })
hl("BranchSelectorGone", { fg = r.errorForeground })
hl("BranchSelectorSubject", { fg = r.textMuted })
hl("BranchSelectorTime", { fg = r.textMuted })
hl("BranchSelectorWorktree", { fg = r.warningForeground })

-- Theme picker swatches -------------------------------------------------------

for _, entry in ipairs(palette.list()) do
	for i, color in ipairs(entry.swatches or {}) do
		hl(string.format("MistcodeSwatch_%s_%d", entry.id, i), { fg = color })
	end
end

-- Markdown viewer (render-markdown.nvim) ---------------------------------------

hl("RenderMarkdownH1", { fg = accent_text, bold = true })
hl("RenderMarkdownH2", { fg = r.text, bold = true })
hl("RenderMarkdownH3", { fg = accent_text, bold = true })
hl("RenderMarkdownH4", { fg = r.text, bold = true })
hl("RenderMarkdownH5", { fg = r.textMuted, bold = true })
hl("RenderMarkdownH6", { fg = r.textMuted, bold = true })
hl("RenderMarkdownH1Bg", { bg = mix(r.accent, r.canvas, light and 0.12 or 0.16) })
hl("RenderMarkdownH2Bg", { bg = mix(r.text, r.canvas, light and 0.04 or 0.06) })
hl("RenderMarkdownH3Bg", { bg = mix(r.text, r.canvas, light and 0.03 or 0.04) })
hl("RenderMarkdownH4Bg", { bg = r.canvas })
hl("RenderMarkdownH5Bg", { bg = r.canvas })
hl("RenderMarkdownH6Bg", { bg = r.canvas })
hl("RenderMarkdownCode", { bg = r.codeBackground })
hl("RenderMarkdownCodeBorder", { fg = mix(r.text, r.border, 0.25), bg = r.codeBackground })
hl("RenderMarkdownCodeInfo", { fg = r.textMuted, bg = r.codeBackground })
hl("RenderMarkdownCodeFallback", { fg = r.text, bg = r.codeBackground })
hl("RenderMarkdownCodeInline", { fg = r.text, bg = mix(r.text, r.canvas, light and 0.08 or 0.10) })
hl("RenderMarkdownInlineHighlight", { fg = r.text, bg = mix(r.accent, r.canvas, light and 0.10 or 0.14) })
hl("RenderMarkdownBullet", { fg = accent_text })
hl("RenderMarkdownDash", { fg = mix(r.text, r.border, 0.30) })
hl("RenderMarkdownQuote", { fg = accent_text })
for i = 1, 6 do
	hl("RenderMarkdownQuote" .. i, { fg = accent_text })
end
hl("RenderMarkdownUnchecked", { fg = r.textMuted })
hl("RenderMarkdownChecked", { fg = git_add })
hl("RenderMarkdownTodo", { fg = r.warningForeground })
hl("RenderMarkdownTableHead", { fg = r.text, bold = true })
hl("RenderMarkdownTableRow", { fg = r.text })
hl("RenderMarkdownLink", { fg = accent_text, underline = true })
hl("RenderMarkdownLinkTitle", { fg = r.textMuted })
hl("RenderMarkdownWikiLink", { fg = accent_text, underline = true })
hl("RenderMarkdownSuccess", { fg = git_add, bold = true })
hl("RenderMarkdownInfo", { fg = r.updateForeground, bold = true })
hl("RenderMarkdownHint", { fg = accent_text, bold = true })
hl("RenderMarkdownWarn", { fg = r.warningForeground, bold = true })
hl("RenderMarkdownError", { fg = r.errorForeground, bold = true })
hl("RenderMarkdownMath", { fg = s.number })
hl("RenderMarkdownHtmlComment", { fg = s.comment })
hl("RenderMarkdownSign", { fg = r.textMuted })
hl("RenderMarkdownIndent", { fg = r.border })
hl("RenderMarkdownPadding", { bg = r.canvas })

-- Terminal palette ------------------------------------------------------------

for i, color in ipairs(p.ansi) do
	vim.g["terminal_color_" .. (i - 1)] = color
end

-- Keep the palette in sync when the appearance changes ------------------------

local group = vim.api.nvim_create_augroup("MistcodeTheme", { clear = true })
vim.api.nvim_create_autocmd("OptionSet", {
	group = group,
	pattern = "background",
	callback = function()
		if vim.g.colors_name == "mistcode" then
			vim.schedule(function()
				if vim.g.colors_name == "mistcode" then
					vim.cmd.colorscheme("mistcode")
				end
			end)
		end
	end,
})
