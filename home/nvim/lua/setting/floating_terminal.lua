-- <F12> でフローティングターミナルを開閉する.
-- 隠してもジョブは走り続け, もう一度 <F12> で同じ buffer (同じプロセス) に戻る.
if not Snacks then
  return
end

-- auto_close = false: ジョブ終了時に buffer を捨てず, 出力を残す.
local function toggle()
  Snacks.terminal.toggle(nil, { start_insert = true, auto_close = false })
end

vim.keymap.set('n', '<F12>', toggle, { desc = 'フローティングターミナルを開閉' })

-- terminal モードの <F12> はそのままだとジョブに送られ float が隠れないため,
-- stopinsert してから toggle する.
vim.keymap.set('t', '<F12>', function()
  vim.cmd('stopinsert')
  toggle()
end, { desc = 'フローティングターミナルを隠す' })
