-- background が 'light' だと bamboo が style を強制的に 'light' にするので明示する
-- （Neovim はターミナルの背景色を自動判定するため、'light' になることがある）
vim.o.background = 'dark'

-- require('bamboo').setup {
--   -- Main options --
--   -- NOTE: to use the light theme, set `vim.o.background = 'light'`
--   style = 'multiplex', -- Choose between 'vulgaris' (regular), 'multiplex' (greener), and 'light'
-- }
-- require('bamboo').load()

vim.cmd.colorscheme("nanos")
