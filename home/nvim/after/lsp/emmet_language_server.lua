-- upstream (nvim-lspconfig) の emmet_language_server に対する上書き。
-- 旧 emmet-ls (aca/emmet-ls) は開発が止まっているため、設定名・実行ファイル名とも
-- upstream の emmet_language_server / emmet-language-server に合わせている
-- (home.nix の emmet-language-server に対応)。
-- 上書きするのは filetypes だけ。cmd / root_markers は upstream を使う。
---@type vim.lsp.Config
return {
  filetypes = {
    'astro',
    'css',
    'eruby',
    'html',
    'htmlangular',
    'htmldjango',
    'javascriptreact',
    'less',
    'sass',
    'scss',
    'svelte',
    'templ',
    'typescriptreact',
    'vue',
    'ejs',
  },
}
