-- upstream (nvim-lspconfig) の clangd に対する上書き。
-- 実行ファイルは home.nix の clang-tools (bin/clangd)。
-- 上書きするのは cmd のフラグと init_options だけ。
-- root_markers / get_language_id / capabilities / on_init / on_attach
-- (LspClangdSwitchSourceHeader 等) は upstream を使う。
---@type vim.lsp.Config
return {
  cmd = {
    'clangd',
    '--background-index',
    '--clang-tidy',
    '--log=verbose',
  },
  init_options = {
    fallbackFlags = { '-std=c++17' },
  },
}
