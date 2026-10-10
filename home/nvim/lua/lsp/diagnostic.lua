-- 診断の表示設定

vim.diagnostic.config({
  virtual_text = { prefix = '●', spacing = 4 },
  signs = true,
  underline = true,
  update_in_insert = false,
  severity_sort = true,
  float = {
    border = 'rounded',
    source = true,
    header = '',
    prefix = '',
  },
})

-- CursorHold は updatetime (既定 4000ms) 経過後に発火する。
-- カーソル下の診断 float が重く感じるため下げる。
-- setting/basic.lua の autocompletedelay とは独立した、グローバルな設定。
vim.opt.updatetime = 500

vim.api.nvim_create_autocmd({ 'CursorHold', 'CursorHoldI' }, {
  group = vim.api.nvim_create_augroup('float_diagnostic', { clear = true }),
  callback = function()
    vim.diagnostic.open_float(nil, { focus = false })
  end,
})
