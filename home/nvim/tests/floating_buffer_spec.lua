-- lua/setting/floating_buffer.lua の headless 機能テスト.
--
-- 実行方法 (リポジトリのどこからでも可):
--     ./home/nvim/tests/run-floating-buffer.sh
--
-- 一覧を開くのは <leader>b の callback を直接呼ぶ形 (leader 待ちを避けるため).
-- 一覧内のキー (q / zo / zv / zs / bd / ?) は必ず実キー入力経由で叩く.
-- 一覧バッファの残り (wipe されているか), 一覧の除外条件, 無効な行を叩いたときの
-- ガードを主に見る.

local api = vim.api
local fn = vim.fn

vim.g.mapleader = ' '
local ok_mod = pcall(require, 'setting.floating_buffer')
if not ok_mod then
  print('SKIP: setting.floating_buffer が読み込めません')
  print('== 0 passed, 0 failed ==')
  return
end

local root = (vim.uv.os_tmpdir() or '/tmp')
  .. '/nvim-floating-buffer-test-'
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

-- [[一覧の開閉]]

local function open_listing()
  for _, k in ipairs(api.nvim_get_keymap('n')) do
    if k.lhs == ' b' and type(k.callback) == 'function' then
      k.callback()
      vim.wait(200, function() return false end)
      return api.nvim_get_current_buf()
    end
  end
  error('<leader>b のキーマップが見つかりません')
end

local function listing_lines(buf)
  return api.nvim_buf_get_lines(buf or api.nvim_get_current_buf(), 0, -1, false)
end

--- 一覧行を完全一致で探し、そこにカーソルを置いて行番号を返す.
local function goto_entry(buf, pat)
  for i, l in ipairs(listing_lines(buf)) do
    if l == pat then
      api.nvim_win_set_cursor(0, { i, 0 })
      return i
    end
  end
  return nil
end

-- [[バッファの下準備]]

--- 一覧に出る (listed + loaded) バッファを作る.
local function add_buf(rel)
  local b = fn.bufadd(root .. '/' .. rel)
  fn.bufload(b)
  vim.bo[b].buflisted = true
  return b
end

local function entry(bufnr, rel)
  return ('%d: %s'):format(bufnr, rel)
end

local function setup()
  api.nvim_set_current_dir(root)
  api.nvim_command('silent! 1only')
end

-- ======================================================================

fn.mkdir(root, 'p')
setup()

-- [1] 一覧に listed バッファが出る / dir 形式と [Tag] 名は除外
local alpha = add_buf('alpha.txt')
local beta = add_buf('beta.txt')
local weird = add_buf('9: weird.txt')
local dirbuf = fn.bufadd(root .. '/subdir/')
vim.bo[dirbuf].buflisted = true
local tagbuf = fn.bufadd(root .. '/[Msg]')
vim.bo[tagbuf].buflisted = true

local lb = open_listing()
local lines = listing_lines(lb)
check(
  'listed バッファが一覧に出る',
  goto_entry(lb, entry(alpha, 'alpha.txt'))
    and goto_entry(lb, entry(beta, 'beta.txt'))
    and goto_entry(lb, entry(weird, '9: weird.txt')),
  vim.inspect(lines)
)
check('末尾 / の dir 形式バッファは除外', not table.concat(lines, '\n'):match('subdir'))
check('[Msg] などのタグ名は除外', not table.concat(lines, '\n'):match('%[Msg%]'))
-- buflisted なのは alpha / beta / weird と起動時バッファ ([No Name]) の 4 件のみ.
check('一覧は listed バッファのみ (dir / タグ名は数に入らない)', #lines == 4, vim.inspect(lines))

-- [2] q で一覧を閉じると wipe される (幽霊バッファを残さない)
feed('q')
check('q で一覧ウィンドウが閉じる', #fn.getwininfo() == 1, vim.inspect(fn.getwininfo()))
check('q で一覧バッファが wipe される', not api.nvim_buf_is_valid(lb))

-- [3] bd で削除 + 一覧が再描画される
lb = open_listing()
local rows_before = #listing_lines(lb)
goto_entry(lb, entry(alpha, 'alpha.txt'))
feed('bd')
check('bd でバッファが消える', not api.nvim_buf_is_valid(alpha))
check('bd 後に一覧が減っている', #listing_lines(lb) == rows_before - 1, vim.inspect(listing_lines(lb)))
check('bd 後も一覧が開いたまま', api.nvim_buf_is_valid(lb) and #fn.getbufinfo(lb)[1].windows == 1)

-- [4] 名前の中に `9:` を含むバッファでも、同じ名前行を叩くとそのバッファが消える
lb = open_listing()
goto_entry(lb, entry(weird, '9: weird.txt'))
local beta_before = api.nvim_buf_is_valid(beta)
feed('bd')
check(
  '名前に `:` と数字を含む行の bd は正しいバッファを消す',
  not api.nvim_buf_is_valid(weird) and api.nvim_buf_is_valid(beta) == beta_before,
  vim.inspect(listing_lines(lb))
)
feed('q')

-- [5] 変更済みバッファの bd は E89 をそのまま出さず、一覧はそのまま残る
vim.bo[beta].modified = true
lb = open_listing()
goto_entry(lb, entry(beta, 'beta.txt'))
feed('bd')
local m = msg()
check(
  '変更済みバッファの bd は警告になる',
  api.nvim_buf_is_valid(beta) and m:match('buffer: bd') ~= nil and m:match('未保存') ~= nil,
  m:sub(-400)
)
check('変更済みバッファの bd で E89 が素に出ない', m:match('E89') == nil, m:sub(-400))
check(
  '変更済みバッファの bd 後も一覧が残る',
  api.nvim_buf_is_valid(lb) and #fn.getbufinfo(lb)[1].windows == 1
)
feed('q')

-- [6] 一覧を開いた後に別経路で消された行 (stale) を叩いても壊れない
local gamma = add_buf('gamma.txt')
lb = open_listing()
local gamma_row = goto_entry(lb, entry(gamma, 'gamma.txt'))
check('stale テスト用の行が見つかる', gamma_row)
pcall(api.nvim_buf_delete, gamma, { force = true }) -- 一覧の行は作り直されていない
api.nvim_win_set_cursor(0, { gamma_row or 1, 0 })
feed('bd')
m = msg()
check('stale 行の bd は警告して止まる', m:match('もう存在しません') ~= nil, m:sub(-400))
check('stale 行の bd で一覧は消えない', api.nvim_buf_is_valid(lb) and #fn.getbufinfo(lb)[1].windows == 1)
feed('zo')
m = msg()
check('stale 行の zo は警告して止まる', m:match('もう存在しません') ~= nil, m:sub(-400))
check('stale 行の zo で一覧は消えない', api.nvim_buf_is_valid(lb) and #fn.getbufinfo(lb)[1].windows == 1)
feed('q')

-- [7] zo: 前のウィンドウに開いて一覧は wipe
api.nvim_command('split ' .. fn.fnameescape(root .. '/host.txt'))
local prev_win = api.nvim_get_current_win()
api.nvim_command('wincmd w')
lb = open_listing()
goto_entry(lb, entry(beta, 'beta.txt'))
feed('zo')
check(
  'zo で選択バッファがウィンドウに表示される',
  #fn.getbufinfo(beta)[1].windows >= 1,
  vim.inspect(fn.getbufinfo(beta))
)
check('zo で一覧バッファが wipe される', not api.nvim_buf_is_valid(lb))
api.nvim_win_set_buf(prev_win, fn.bufadd(root .. '/host.txt'))
api.nvim_command('silent! only')

-- [8] zv / zs で分割して開く
-- 単一ウィンドウだと target_win() が一覧フローティング自身を返す (winnr('#') が 0 のため)
-- で、その場合一覧の全ウィンドウが閉まる. 実運用と同じく先に実ウィンドウを 2 つ作っておく.
api.nvim_command('silent! only')
api.nvim_command('split ' .. fn.fnameescape(root .. '/host.txt'))
api.nvim_command('wincmd w')
local wins_base = #fn.getwininfo()
check('zv 用に実ウィンドウが 2 つある', wins_base == 2, vim.inspect(fn.getwininfo()))

lb = open_listing()
goto_entry(lb, entry(beta, 'beta.txt'))
feed('zv')
check('zv でウィンドウが増える', #fn.getwininfo() == wins_base + 1, vim.inspect(fn.getwininfo()))
check('zv で選択バッファが表示される', #fn.getbufinfo(beta)[1].windows >= 1)
check('zv で一覧が wipe される', not api.nvim_buf_is_valid(lb))

api.nvim_command('silent! only')
api.nvim_command('split ' .. fn.fnameescape(root .. '/host.txt'))
api.nvim_command('wincmd w')
wins_base = #fn.getwininfo()

lb = open_listing()
goto_entry(lb, entry(beta, 'beta.txt'))
feed('zs')
check('zs でウィンドウが増える', #fn.getwininfo() == wins_base + 1, vim.inspect(fn.getwininfo()))
check('zs で選択バッファが表示される', #fn.getbufinfo(beta)[1].windows >= 1)
check('zs で一覧が wipe される', not api.nvim_buf_is_valid(lb))
api.nvim_command('silent! only')

-- [9] ? ヘルプは KEYMAPS と同じ語句で出る
lb = open_listing()
feed('?')
m = msg()
check('? ヘルプにキー一覧が出る', m:match('Key Mapping') ~= nil and m:match('bd: ') ~= nil, m:sub(-400))
check('? ヘルプの prefix が buffer: になっている', m:match('dir: ') == nil, m:sub(-400))
feed('q')

fn.delete(root, 'rf')
print(('== %d passed, %d failed =='):format(pass, failn))
