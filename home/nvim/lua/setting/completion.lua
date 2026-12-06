-- built in completion
vim.opt.autocomplete = true
vim.opt.autocompletedelay = 200
-- ポップアップメニューに罫線を追加
vim.opt.pumborder = 'rounded'
vim.opt.winborder = 'rounded'
vim.opt.complete = 'd^5,o^10,t^5,f'
vim.opt.completeopt = {
  'menu', -- 補完メニューを表示する
  'menuone', -- 候補が1つでも補完メニューを表示する
  'noinsert', -- 補完候補を決定するまでメニューのアイテムをバッファに挿入しない
  'popup', -- popupを入れると候補の説明がプレビューされる
  'noselect', -- 候補を自動選択しない
}

-- HACK: ドキュメントポップアップに無理やりボーダーを付ける
-- 現状 winborder や completeopt=popup だけではドキュメントfloatのボーダーを制御できない
-- https://github.com/neovim/neovim/issues/38248
-- 将来的に completepopup オプション等が実装されればこのワークアラウンドは不要になる
local orignal_complete_set = vim.api.nvim__complete_set
vim.api.nvim__complete_set = function(...)
  local result = orignal_complete_set(...)
  if result and result.winid then
    pcall(vim.api.nvim_win_set_config, result.winid, { border = 'rounded' })
  end
  return result
end

-- コマンドラインで自動補完を有効にするための設定
vim.api.nvim_create_autocmd('CmdlineChanged', {
  pattern = { ':', '\\', '/', '?' },
  callback = function()
    vim.fn.wildtrigger()
    vim.o.wildmode = 'noselect:lastused,full'
    vim.o.wildoptions = 'pum,fuzzy'
  end,
  desc = 'commadline auto complete',
})
vim.keymap.set(
  'c',
  '<Up>',
  function()
    return vim.fn.wildmenumode() == 1 and '<C-p>' or '<Up>'
  end,
  { expr = true, desc = '<C-p> with menu, else <Up>.' }
)
vim.keymap.set(
  'c',
  '<Down>',
  function()
    return vim.fn.wildmenumode() == 1 and '<C-n>' or '<Down>'
  end,
  { expr = true, desc = '<C-n> with menu, else <Down>.' }
)
vim.keymap.set(
  'c',
  '<CR>',
  function()
    return vim.fn.wildmenumode() == 1 and '<C-y>' or '<CR>'
  end,
  { expr = true, desc = '<C-y> with menu, else <CR>.' }
)
