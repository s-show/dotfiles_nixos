-- lua/setting/floating_terminal.lua の headless 機能テスト.
--
-- 実行方法 (リポジトリのどこからでも可):
--     ./home/nvim/tests/run-floating-terminal.sh
--
-- 実 snacks.nvim を使い, <F12> の開閉で同じ terminal buffer に戻ることを見る.

local api = vim.api

local snacks_dir = vim.fn.stdpath('data') .. '/lazy/snacks.nvim'
if vim.fn.isdirectory(snacks_dir) == 0 then
  print('SKIP: snacks.nvim が見つかりません (' .. snacks_dir .. ')')
  print('== 0 passed, 0 failed ==')
  return
end
vim.opt.rtp:prepend(snacks_dir)
local ok_snacks, snacks = pcall(require, 'snacks')
if not ok_snacks then
  print('SKIP: snacks.nvim が読み込めません')
  print('== 0 passed, 0 failed ==')
  return
end
_G.Snacks = snacks

local ok_mod = pcall(require, 'setting.floating_terminal')
if not ok_mod then
  print('SKIP: setting.floating_terminal が読み込めません')
  print('== 0 passed, 0 failed ==')
  return
end

local pass, failn = 0, 0
local function check(name, ok, extra)
  if ok then
    pass = pass + 1
    print('PASS ' .. name)
  else
    failn = failn + 1
    print('FAIL ' .. name .. (extra and (' :: ' .. tostring(extra)) or ''))
  end
  io.stdout:flush()
end

local function mapping(mode)
  for _, k in ipairs(api.nvim_get_keymap(mode)) do
    if k.lhs == '<F12>' then return k end
  end
end

local function wait(ms)
  vim.wait(ms, function() return false end)
end

local function term_win()
  for _, w in ipairs(api.nvim_list_wins()) do
    if vim.bo[api.nvim_win_get_buf(w)].buftype == 'terminal' then return w end
  end
end

-- [1] マッピング
check('<F12> が n モードに割り当てられている', mapping('n') ~= nil)
check('<F12> が t モードに割り当てられている', mapping('t') ~= nil)

-- [2] 開く
mapping('n').callback()
wait(300)
local win = term_win()
check('1 回目の toggle で terminal window が開く', win ~= nil)
local buf = win and api.nvim_win_get_buf(win)

-- [3] 隠す: window は消えるが buffer は生きている
mapping('n').callback()
wait(300)
check('2 回目の toggle で terminal window が隠れる', term_win() == nil)
check('隠している間も terminal buffer はロードされたまま', buf ~= nil and api.nvim_buf_is_loaded(buf))

-- [4] 戻る: 同じ buffer
mapping('n').callback()
wait(300)
local win2 = term_win()
check(
  '3 回目の toggle で同じ buffer に戻る',
  win2 ~= nil and buf ~= nil and api.nvim_win_get_buf(win2) == buf,
  win2 and api.nvim_win_get_buf(win2)
)

-- [5] terminal モード側のマッピングでも隠せる
mapping('t').callback()
wait(300)
check('t モードの <F12> でも隠れる', term_win() == nil)
check('t モードで隠した後も同じ buffer が生きている', buf ~= nil and api.nvim_buf_is_loaded(buf))

print(('== %d passed, %d failed =='):format(pass, failn))
