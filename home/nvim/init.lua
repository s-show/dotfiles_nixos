-- 分割した設定ファイルを読み込む
-- プラグインと設定ファイルの読み込み順を間違えるとエラーになるので、
-- 読み込み順は適宜調整している。
require('setting.keymapping')
require('setting.user_interface')
require('setting.basic')
require('setting.completion')

-- Bootstrap lazy.nvim
local lazypath = vim.fn.stdpath("data") .. "/lazy/lazy.nvim"
if not (vim.uv or vim.loop).fs_stat(lazypath) then
  local lazyrepo = "https://github.com/folke/lazy.nvim.git"
  local out = vim.fn.system({ "git", "clone", "--filter=blob:none", "--branch=stable", lazyrepo, lazypath })
  if vim.v.shell_error ~= 0 then
    vim.api.nvim_echo({
      { "Failed to clone lazy.nvim:\n", "ErrorMsg" },
      { out, "WarningMsg" },

      { "\nPress any key to exit..." },
    }, true, {})
    vim.fn.getchar()
    os.exit(1)
  end
end
vim.opt.rtp:prepend(lazypath)

require("lazy").setup({
  dev = {
    path = "~/ghq/github.com/s-show",
    patterns = {
      -- 'extend_word_motion.nvim',
      -- 'ft_mapper.nvim',
      -- 'ddu-source-source',
      -- 'fyler.nvim'
    },
  },
  spec = {
    import = 'plugins',
  }
})

-- 分割した設定ファイルを読み込む
require('setting.colorscheme')
require('setting.lualine')
require('lsp.init')
require('setting.lexima')
-- require('setting.blink-cmp')
require('setting.ddu')
-- require('setting.skkeleton')
require('setting.clipboard')
require('setting.chowcho-nvim')
require('setting.denops-signature_help')
require('setting.nvim-treesitter')
require('setting.denops-popup-preview-vim')
require('setting.aerial-nvim')
require('setting.nvim-colorizer')
require('setting.nvim-aibo')
require('setting.snacks-nvim')
require('setting.mini-ai')
require('setting.restart_wrapper')
require('setting.quickrun_codeblock')
require('setting.quickfix-preview')
require('setting.cmdwin')
require('setting.vim-gin')
-- require('setting.operate_tmux')
require('setting.floating_dir')
require('setting.floating_fd')
require('setting.floating_register')
require('setting.floating_buffer')
vim.cmd('source ~/.config/nvim/lua/setting/helpfile_formatter.vim')
vim.cmd('source ~/.config/nvim/lua/setting/AbbrevCmd.vim')

-- 特定のディレクトリだけで有効な設定を追加するための設定
vim.o.exrc = true
vim.o.secure = true
