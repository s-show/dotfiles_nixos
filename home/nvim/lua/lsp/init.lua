-- LSP の有効化戦略。
--
-- サーバー個別の定義 (cmd / filetypes / root_markers / settings) は after/lsp/<name>.lua に置く。
-- <name> が upstream (nvim-lspconfig) の設定名と一致していれば自動でマージされるため、
-- 上書きしたいキーだけを書けばよい。
--
-- vim.lsp.enable() は filetypes と root_markers を見て必要なバッファに自動で attach する。
-- 以前のように FileType autocmd で attach 制御や重複起動防止を行う必要はない。

if vim.fn.has('nvim-0.11') == 0 then
  -- vim.lsp.config / vim.lsp.enable が無い古い Neovim では何もしない
  return
end

-- 有効化するサーバーと、その実行ファイル名。
-- bin は home.nix の "Language servers and formatters" のパッケージに対応させる。
-- PATH に実行ファイルが無いサーバーは有効化しない: Neovim は LSP の起動失敗を
-- 通知しないため、放置すると「設定はあるが動かない」状態が黙って残る。
--
-- eslint は未 enable。nixpkgs に vscode-eslint-language-server を提供する
-- パッケージがない (pkgs.eslint は CLI であり LSP サーバーではない) ため、
-- 有効化しても起動できない。使うなら npm 側で入れる必要がある。
---@type { name: string, bin: string }[]
local servers = {
  { name = 'bashls', bin = 'bash-language-server' },
  { name = 'clangd', bin = 'clangd' },
  { name = 'cssls', bin = 'vscode-css-language-server' },
  { name = 'emmet_language_server', bin = 'emmet-language-server' },
  { name = 'html', bin = 'vscode-html-language-server' },
  { name = 'lua_ls', bin = 'lua-language-server' },
  { name = 'nixd', bin = 'nixd' },
  { name = 'ruby_lsp', bin = 'ruby-lsp' },
  { name = 'ts_ls', bin = 'typescript-language-server' },
  { name = 'vimls', bin = 'vim-language-server' },
  { name = 'gopls', bin = 'gopls' },
}

for _, server in ipairs(servers) do
  if vim.fn.executable(server.bin) == 1 then
    vim.lsp.enable(server.name)
  end
end

-- CSS などの色値を virtual text で表示する。
-- filter は table (nil で全バッファ)。以前のような 0 を渡すと
-- "filter: expected table, got number" で失敗する（旧コードは pcall で握り潰していた）。
vim.lsp.document_color.enable(true, nil, { style = 'virtual' })

require('lsp.diagnostic')
require('lsp.maps')
