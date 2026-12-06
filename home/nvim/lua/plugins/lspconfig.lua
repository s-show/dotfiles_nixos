return {
  {
    -- LSP サーバーの既成設定集。`require('lspconfig')` は使わない。
    -- このプラグインの lsp/ ディレクトリが runtimepath に足されることで
    -- after/lsp/<name>.lua が同名の設定として自動マージされ、
    -- vim.lsp.enable() で有効化する（home/nvim/lua/lsp/init.lua 参照）。
    'neovim/nvim-lspconfig',
  },
}
