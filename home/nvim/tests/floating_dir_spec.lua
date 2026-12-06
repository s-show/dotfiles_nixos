-- lua/setting/floating_dir.lua の headless 機能テスト.
--
-- 実行方法 (リポジトリのどこからでも可):
--     ./home/nvim/tests/run-floating-dir.sh
--
-- 実ファイル名に空白・#・'・改行を含むエントリを並べ, 実キー入力経由で
-- dd / o / r / zd / zy / zp / zo / zv / q / - / ? を操作して fs の状態を検証する.
-- 一覧描画は nvim.dir.open を直接呼ぶ (plugin/dir.lua の BufEnter 経路は
-- VimEnter 済みの headless では発火しない). DirReadPost -> setup_keymaps は本番と同じ経路.
--
-- 注意: input() プロンプト送信中に nested な feedkeys を組むと headless で止まるため,
-- キーと入力本文は必ず同じ feed() 呼び出しで渡す.

local api = vim.api
local fn = vim.fn

local ok_dir, dirmod = pcall(require, 'nvim.dir')
local fs_ok, fsprov = pcall(require, 'nvim.dir.fs')
if not ok_dir or not fs_ok then
  print('SKIP: nvim.dir がありません (Neovim 0.12 以降が必要)')
  print('== 0 passed, 0 failed ==')
  return
end

local NL = '\0' -- 一覧行で改行が NUL にエンコードされる (nvim/dir.lua:encode_name)
local RAW = string.char(10) -- 実ファイル名に入る改行
local root = (vim.uv.os_tmpdir() or '/tmp')
  .. '/nvim-floating-dir-test-'
  .. tostring((vim.uv.os_getpid and vim.uv.os_getpid()) or vim.uv.now())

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

local function msg()
  return api.nvim_exec2('messages', { output = true }).output
end

local function feed(keys)
  api.nvim_feedkeys(api.nvim_replace_termcodes(keys, true, false, true), 'mtx', false)
  vim.wait(400, function() return false end)
end

--- 一覧行を完全一致で探し、そこにカーソルを置く.
local function goto_entry(pat)
  for i, l in ipairs(api.nvim_buf_get_lines(0, 0, -1, false)) do
    if l == pat then
      api.nvim_win_set_cursor(0, { i, 0 })
      return true
    end
  end
  return false
end

local function reset()
  api.nvim_set_current_dir(vim.uv.os_tmpdir() or '/tmp') -- cwd を消さないようにしてから root を作り直す
  fn.delete(root, 'rf')
  fn.mkdir(root .. '/full', 'p')
  fn.mkdir(root .. '/emptydir', 'p')
  fn.writefile({ 'x' }, root .. '/full/x.txt')
  fn.writefile({ 'a' }, root .. '/plain.txt')
  fn.writefile({ 'b' }, root .. '/sp ace.txt')
  fn.writefile({ 'c' }, root .. '/h#hash.txt')
  fn.writefile({ 'd' }, root .. "/q'uote.txt")
  fn.writefile({ 'e' }, root .. '/with' .. RAW .. 'nl.txt')
  api.nvim_set_current_dir(root)
end

--- 一覧を開く. mods は 'edit' | 'vsplit' など.
local function open_listing(dir, mods)
  api.nvim_set_current_dir(dir)
  api.nvim_command((mods or 'edit') .. ' ' .. fn.fnameescape(dir))
  local buf = api.nvim_get_current_buf()
  dirmod.open(buf, fsprov.normalize(dir), fsprov)
  vim.wait(600, function() return false end)
  vim.wait(800, function() return fn.mapcheck('zd', 'n') ~= '' end)
  return api.nvim_get_current_buf()
end

local function fresh()
  reset()
  return open_listing(root)
end

reset()
require('setting.floating_dir')

-- ===== 一覧描画とマッピング =====
local dirbuf = fresh()
check(
  'listing rendered',
  #api.nvim_buf_get_lines(dirbuf, 0, -1, false) == 7,
  #api.nvim_buf_get_lines(dirbuf, 0, -1, false)
)
local dash = fn.maparg('-', 'n', false, true)
check(
  '- is buffer-local <Plug>(nvim-dir-up)',
  dash.rhs == '<Plug>(nvim-dir-up)' and dash.buffer == dirbuf,
  vim.inspect(dash)
)
-- Method A: 一覧/dir バッファは閉じた時点で wipe する運用 (unload は幽霊を残す)
check('bufhidden = wipe', vim.bo[dirbuf].bufhidden == 'wipe', vim.bo[dirbuf].bufhidden)
check(
  'o overrides builtin <Plug>(nvim-dir-split)',
  (fn.maparg('o', 'n', false, true).desc or ''):find('新規作成') ~= nil,
  vim.inspect(fn.maparg('o', 'n', false, true))
)

-- ===== dd =====
dirbuf = fresh()
goto_entry('full/')
feed('dd')
check(
  'dd refuses non-empty dir',
  fn.isdirectory(root .. '/full') == 1 and msg():find('中身があるため削除できません') ~= nil,
  msg():match('dir:[^\n]*')
)

dirbuf = fresh()
goto_entry('emptydir/')
feed('dd')
check('dd removes empty dir', fn.isdirectory(root .. '/emptydir') == 0, msg():match('dir:[^\n]*'))

dirbuf = fresh()
goto_entry("q'uote.txt")
feed('dd')
goto_entry('with' .. NL .. 'nl.txt')
feed('dd')
check("dd removes q'uote.txt", fn.filereadable(root .. "/q'uote.txt") == 0, msg():match('dir:[^\n]*'))
check(
  'dd removes name with newline',
  fn.filereadable(root .. '/with' .. RAW .. 'nl.txt') == 0,
  msg():match('dir:[^\n]*')
)

dirbuf = fresh()
goto_entry('full/')
feed('zo')
check(
  'zo on dir refused with reason',
  msg():find('ディレクトリには使えません') ~= nil,
  msg():match('dir:[^\n]*')
)

-- ===== zd / zp : 一覧を subdir へ移動してから貼り付け =====
dirbuf = fresh()
goto_entry('sp ace.txt')
feed('zd')
goto_entry('plain.txt')
feed('zp')
check(
  'paste into same listing dir is refused',
  fn.filereadable(root .. '/plain.txt') == 1 and msg():find('貼り付け先が同じ') ~= nil,
  msg():match('dir:[^\n]*')
)

dirbuf = fresh()
goto_entry('sp ace.txt')
feed('zd')
goto_entry('full/')
feed('<CR>') -- 一覧を full/ へ移動 (本番のフローそのもの)
feed('zp')
check(
  'zd + navigate + zp moves "sp ace.txt" into full/',
  fn.filereadable(root .. '/sp ace.txt') == 0 and fn.filereadable(root .. '/full/sp ace.txt') == 1,
  msg():match('dir:[^\n]*')
)
check(
  'listing shows the moved file',
  table.concat(api.nvim_buf_get_lines(0, 0, -1, false), '|'):find('sp ace.txt') ~= nil,
  table.concat(api.nvim_buf_get_lines(0, 0, -1, false), '|')
)
goto_entry('x.txt')
feed('zp')
check('clipboard cleared after successful paste', msg():find('貼り付け元がありません') ~= nil)

-- ===== zy / zp =====
dirbuf = fresh()
goto_entry('h#hash.txt')
feed('zy')
goto_entry('full/')
feed('<CR>')
feed('zp')
check(
  'zy + navigate + zp copies "h#hash.txt"',
  fn.filereadable(root .. '/h#hash.txt') == 1 and fn.filereadable(root .. '/full/h#hash.txt') == 1,
  msg():match('dir:[^\n]*')
)
goto_entry('plain.txt')
feed('zy')
goto_entry('emptydir/')
feed('zp')
check('zy keeps source after copy of file', fn.filereadable(root .. '/h#hash.txt') == 1)

dirbuf = fresh()
goto_entry('emptydir/')
feed('zy')
goto_entry('full/')
feed('<CR>')
feed('zp')
check('zy/zp copies a dir', fn.isdirectory(root .. '/full/emptydir') == 1, msg():match('dir:[^\n]*'))

-- ===== r =====
dirbuf = fresh()
goto_entry('plain.txt')
feed('rnew name.txt\n')
check(
  'r renames with space in new name',
  fn.filereadable(root .. '/plain.txt') == 0 and fn.filereadable(root .. '/new name.txt') == 1,
  msg():match('dir:[^\n]*')
)

dirbuf = fresh() -- 既存名へのリネーム (plain.txt / h#hash.txt は fresh で作り直されている)
goto_entry('plain.txt')
feed('rh#hash.txt\n')
check(
  'r refuses existing dest',
  fn.filereadable(root .. '/plain.txt') == 1 and msg():find('リネーム先が既にあります') ~= nil,
  msg():match('dir:[^\n]*')
)

-- ===== o =====
dirbuf = fresh()
goto_entry('plain.txt')
feed('ofolder sub/\n')
check(
  'o creates folder (trailing /)',
  fn.isdirectory(root .. '/folder sub') == 1 and not msg():find('mkdir 失敗'),
  msg():match('dir:[^\n]*')
)
feed('ofile with space.txt\n')
check('o creates file with space', fn.filereadable(root .. '/file with space.txt') == 1, msg():match('dir:[^\n]*'))
feed('oh#hash.txt\n')
check(
  'o refuses existing file',
  fn.filereadable(root .. '/h#hash.txt') == 1 and msg():find('既にあります') ~= nil
)
check(
  'listing reloaded after create',
  #api.nvim_buf_get_lines(dirbuf, 0, -1, false) == 9,
  #api.nvim_buf_get_lines(dirbuf, 0, -1, false)
)

-- ===== ? =====
feed('?')
local help = msg()
check(
  '? help built from KEYMAPS',
  help:find('dd: 削除（ディレクトリは空のときのみ）') ~= nil
    and help:find('<CR>: ディレクトリを開く') ~= nil
    and help:find('-: 親ディレクトリへ') ~= nil
    and help:find('?: キーマッピングを表示') ~= nil
    and help:find('Key Mapping') ~= nil,
  help:sub(-260)
)

-- ===== zv / zo / q : ファイル窓 + 一覧窓の実戦形態 =====
dirbuf = nil
reset()
api.nvim_command('edit ' .. root .. '/plain.txt')
dirbuf = open_listing(root, 'vsplit') -- 実運用と同じ「ファイル窓 + 一覧窓」
local wins_before = #api.nvim_list_wins()
goto_entry('h#hash.txt')
feed('zv')
local cur = fn.bufname(api.nvim_win_get_buf(api.nvim_get_current_win()))
-- 分割(+1)後に一覧ウィンドウを閉じる(-1)ので正味は同数が正しい
check(
  'zv splits prev window and closes listing',
  #api.nvim_list_wins() == wins_before and cur:find('h#hash.txt') ~= nil,
  ('wins %d->%d cur=%s'):format(wins_before, #api.nvim_list_wins(), cur)
)
local dir_wins = 0
for _, w in ipairs(api.nvim_list_wins()) do
  if api.nvim_win_get_buf(w) == dirbuf then
    dir_wins = dir_wins + 1
  end
end
check(
  'no window shows the dir buffer after zv',
  dir_wins == 0,
  ('dir_wins=%d wins=%d'):format(dir_wins, #api.nvim_list_wins())
)
check('dir buffer wiped after close', not api.nvim_buf_is_valid(dirbuf), tostring(api.nvim_buf_is_valid(dirbuf)))

dirbuf = open_listing(root)
goto_entry('plain.txt')
feed('zo')
check(
  'zo opens file and closes listing',
  fn.bufname(api.nvim_win_get_buf(api.nvim_get_current_win())):find('plain.txt') ~= nil
    and not api.nvim_buf_is_valid(dirbuf),
  fn.bufname(api.nvim_win_get_buf(api.nvim_get_current_win()))
)

-- 単一ウィンドウでも zv が「一覧を閉じてファイルを出す」ことを保つ (winnr('#') == 0 のフォールバック)
for _, w in ipairs(api.nvim_list_wins()) do
  if w ~= api.nvim_get_current_win() then
    api.nvim_win_close(w, true)
  end
end
api.nvim_command('only')
api.nvim_command('edit ' .. root .. '/plain.txt')
dirbuf = open_listing(root)
goto_entry('h#hash.txt')
feed('zv')
local shown, no_dir_win = {}, true
for _, w in ipairs(api.nvim_list_wins()) do
  shown[#shown + 1] = api.nvim_win_get_buf(w)
  if api.nvim_win_get_buf(w) == dirbuf then
    no_dir_win = false
  end
end
check(
  'zv with single window opens file and drops listing',
  no_dir_win and fn.bufname(api.nvim_win_get_buf(api.nvim_get_current_win())):find('h#hash.txt') ~= nil,
  ('wins=%s cur=%s'):format(vim.inspect(shown), fn.bufname(api.nvim_win_get_buf(api.nvim_get_current_win())))
)

-- q で一覧を閉じる (last buffer unload 回避のため他ウィンドウにファイルを出す)
api.nvim_command('vsplit ' .. root .. '/plain.txt')
dirbuf = open_listing(root)
feed('q')
check(
  'q closes listing window',
  api.nvim_get_current_buf() ~= dirbuf and not api.nvim_buf_is_valid(dirbuf),
  ('cur=%s dirbuf=%s valid=%s'):format(api.nvim_get_current_buf(), dirbuf, tostring(api.nvim_buf_is_valid(dirbuf)))
)

-- 後始末 (cwd が消えないよう tmp に退避してから削除)
api.nvim_set_current_dir(vim.uv.os_tmpdir() or '/tmp')
fn.delete(root, 'rf')

print(('\n== %d passed, %d failed =='):format(pass, failn))
io.stdout:flush()
