-- KDL の整形は kdlfmt（home.nix でインストール）。
-- kdlfmt は LSP ではないので vim.lsp.buf.format() (<C-g>f) では扱えない。
-- stdin -> stdout のフィルタとして formatprg に設定し、ネイティブの gq / :%! で使う。
vim.bo.formatprg = 'kdlfmt format -'
