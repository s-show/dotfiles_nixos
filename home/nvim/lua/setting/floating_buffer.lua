-- フローティングウィンドウでバッファリストを表示してバッファを選択する

local float_win = require('util.floating_window')
local tag_match = require('util.tag_match')

local api = vim.api
local map = vim.keymap
local fn = vim.fn

local LEVEL = vim.log.levels

local function warn(msg)
  vim.notify('buffer: ' .. msg, LEVEL.WARN)
end

local function fail(msg)
  vim.notify('buffer: ' .. msg, LEVEL.ERROR)
end

-- [[一覧の状態]]
-- 表示行番号 -> bufnr の表を持つ. 表示文字列の行頭数値を解析すると,
-- 一覧の再描画で行がずれたときや名前に `:` を含むバッファで別バッファを掴む.
local list = { buf = nil, entries = {} }

--- 一覧を作り直す. entries は表示行番号 (1 始まり) -> bufnr.
---@param list_buf integer 一覧バッファ
---@return string[] lines
local function render(list_buf)
  local lines, entries = {}, {}
  -- 一覧に出すのは listed なバッファだけ.
  -- nvim_list_bufs() は unlisted も返すため, lua_ls のワークスペース診断が bufadd() する
  -- 「診断を入れるためだけ」の loaded=0 listed=0 バッファが一覧を埋めていた.
  -- (dir 形式の名前 (末尾 /) と [Cmd]/[Dialog]/[Msg]/[Pager] 系は従来どおり除外)
  for _, info in ipairs(fn.getbufinfo({ buflisted = 1 })) do
    local name = info.name
    if not tag_match.has_tag(name) and name:sub(-1) ~= '/' then
      if name == '' then
        name = '[No Name]'
      end
      entries[#lines + 1] = info.bufnr
      lines[#lines + 1] = ('%d: %s'):format(info.bufnr, fn.fnamemodify(name, ':.'))
    end
  end
  list.entries = entries
  -- bufnr を明示する. 0 (カレント) 頼みにすると一覧以外から呼んだときに別バッファを壊す.
  api.nvim_buf_set_lines(list_buf, 0, -1, false, lines)
  return lines
end

-- [[一覧カーソル行の解釈]]

--- カーソル行が指す bufnr を返す. 使えないエントリなら理由を通知して nil.
---@param op string 通知文に載せるキー名
---@return integer|nil
local function target(op)
  if list.buf == nil or api.nvim_get_current_buf() ~= list.buf then
    warn(('%s: 一覧ウィンドウでしか使えません'):format(op))
    return nil
  end
  local bufnr = list.entries[api.nvim_win_get_cursor(0)[1]]
  if not bufnr then
    warn(('%s: カーソル行は一覧のエントリではありません'):format(op))
    return nil
  end
  -- 一覧を開いた後に別経路で消されることがある (他ウィンドウでの :bdelete など).
  if not api.nvim_buf_is_valid(bufnr) then
    warn(('%s: バッファ %d はもう存在しません'):format(op, bufnr))
    return nil
  end
  return bufnr
end

-- [[ウィンドウ操作]]
-- util.win_split とほぼ同一の split() だが, このファイルは util に依存させない方針.
-- (window_set()/split() の差分検出ロジックは意図的な重複)

--- 現在のウィンドウ ID 集合を集合 (table) として返す.
---@return table<integer, true>
local function window_set()
  local set = {}
  for _, win in ipairs(api.nvim_list_wins()) do
    set[win] = true
  end
  return set
end

---@param winid integer window ID
---@param vertical boolean
---   省略すると現バッファが複製され, 一覧バッファを閉じるときに両方のウィンドウが閉じる.
---@return integer? 新 window ID. 作られなければ nil.
local function split(winid, vertical)
  if winid == 0 then
    warn(('[split] 対象ウィンドウが見つかりません: %s'):format(vim.inspect(winid)))
    return nil
  end
  local command = (vertical and 'vsplit' or 'split')
  local before_win_list = window_set()
  -- 第3引数 true = silent: 画面を書き換えず, 現ウィンドウとカーソル位置を維持する
  fn.win_execute(winid, command, true)
  -- 分割前後の window ID 集合の差分が新しいウィンドウ (既存ウィンドウの ID は不変)
  for _, win in ipairs(api.nvim_list_wins()) do
    if not before_win_list[win] then
      return win
    end
  end
  vim.notify('[split] 新しいウィンドウが作られませんでした (switchbuf 等で既存ウィンドウに移動した可能性)',
    LEVEL.DEBUG)
  return nil
end

-- 現在ウィンドウを移動せず、winid に file を開く
local function open_in_win(bufnr, winid)
  api.nvim_win_set_buf(winid, bufnr)
end

-- 一覧バッファを閉じる. bufhidden='wipe' なのでウィンドウから外れた時点で wipe される.
-- 以前の unload=true は :bunload 相当で wipe しないため, name のない loaded=0 の幽霊を残した.
local function close_list(bufnr)
  if not api.nvim_buf_is_valid(bufnr) then
    return
  end
  -- 表示中のウィンドウを閉じる (ここで wipe が発火しうる).
  -- wipe されると bufnr が無効になるので windows は先に取り出しておく.
  for _, winid in ipairs(fn.getbufinfo(bufnr)[1].windows) do
    pcall(api.nvim_win_close, winid, false)
  end
  -- 表示ウィンドウが無く wipe が発火しなかった場合の掃除.
  -- 唯一のウィンドウに表示されていた場合は上の pcall で落ちるためこの枝で拾う.
  if api.nvim_buf_is_valid(bufnr) then
    pcall(api.nvim_buf_delete, bufnr, { force = false })
  end
  list.buf = nil
end

-- 一覧を開く先のウィンドウ. 単一ウィンドウのとき winnr('#') は 0 で,
-- win_getid(0) も 0 なので、そのままでは split() が拒绝して zo/zv/zs が無反応になる.
local function target_win()
  local id = fn.win_getid(fn.winnr('#'))
  return id ~= 0 and id or api.nvim_get_current_win()
end

-- 現在カーソル上のバッファを Previous_window に開き、一覧バッファを閉じる
---@param op string 通知文に載せるキー名
local function open_in_prev_win(close_bufnr, op)
  local open_bufnr = target(op)
  if not open_bufnr then
    return
  end
  open_in_win(open_bufnr, target_win())
  close_list(close_bufnr)
end

-- 選択したファイルを垂直/水平分割したウィンドウで開く
local function open_in_split_win(close_bufnr, vertical)
  local op = vertical and 'zv' or 'zs'
  -- 分割前に弾く. 分割後に abort すると空ウィンドウが残る.
  local open_bufnr = target(op)
  if not open_bufnr then
    return
  end
  -- 開くファイルを split に渡すので, 新ウィンドウには一覧バッファが乗らない.
  local new_win_id = split(target_win(), vertical)
  if not new_win_id then
    return
  end
  close_list(close_bufnr)
  api.nvim_win_set_buf(new_win_id, open_bufnr)
  api.nvim_set_current_win(new_win_id)
end

local function open_entry(bufnr)
  local entry = target('zo')
  if not entry then
    warn('<CR>: カーソル行が読み取れないか、存在しないパスです')
    return
  end
  open_in_prev_win(bufnr)
end

-- [[バッファ操作]]

--- カーソル行のバッファを削除し, 一覧を作り直す.
local function delete_buffer(list_buf)
  local bufnr = target('bd')
  if not bufnr then
    return false
  end
  -- 変更済みのバッファは force = false で E89 が core 側から素に出る (pcall でも抑えられない).
  -- 先に確認して、保存/強制削除の選択肢が分かる警告にする。
  if vim.bo[bufnr].modified then
    warn(('bd: %d は未保存の変更があります（先に保存するか、:bdelete! %d で強制削除）'):format(bufnr, bufnr))
    return false
  end
  local ok, err = pcall(api.nvim_buf_delete, bufnr, { force = false })
  if not ok then
    fail(('bd: %s'):format(err))
    return false
  end
  render(list_buf)
  return true
end

-- [[キーマップ]]
-- 単一の定義からキー割り当てと ? ヘルプ文面の両方を作る（二重管理の防止）.
-- rhs(bufnr) が実際の RHS を返す. remap = true は <Plug> へ飛ぶものだけ.
-- KEYMAPS の内側から keymap_help を参照するには, 前方宣言が要る.
-- (後方にある local を_closure_ から見ると, コンパイル時にスコープ外でグローバル参照になり nil になる)
local keymap_help

local KEYMAPS = {
  {
    lhs = 'q',
    desc = '閉じる（一覧ウィンドウを閉じてバッファを wipe）',
    rhs = function(b)
      return function() close_list(b) end
    end,
  },
  {
    lhs = 'zo',
    desc = '開いて一覧を閉じる',
    rhs = function(b)
      return function() open_in_prev_win(b, 'zo') end
    end,
  },
  {
    lhs = 'zv',
    desc = '垂直分割で開いて一覧を閉じる',
    rhs = function(b)
      return function() open_in_split_win(b, true) end
    end,
  },
  {
    lhs = 'zs',
    desc = '水平分割で開いて一覧を閉じる',
    rhs = function(b)
      return function() open_in_split_win(b, false) end
    end,
  },
  {
    lhs = '<CR>',
    desc = 'ファイルを開いて一覧を閉じる',
    rhs = function(b)
      return function() open_in_prev_win(b, '<CR>') end
    end,
  },
  {
    lhs = 'bd',
    desc = 'バッファを削除する',
    rhs = function(b)
      return function() delete_buffer(b) end
    end,
  },
  {
    lhs = '?',
    desc = 'キーマッピングを表示',
    rhs = function()
      return keymap_help
    end,
  },
}

--- KEYMAPS から ? ヘルプ文面を作る（desc と同じソース）.
keymap_help = function()
  local lines = { 'Key Mapping', '================' }
  for _, k in ipairs(KEYMAPS) do
    lines[#lines + 1] = ('%s: %s'):format(k.lhs, k.desc)
  end
  vim.notify(table.concat(lines, "\n"))
end

-- opts は bufnr ごとに新規生成するので、テーブルを共有して desc が混ざる事故がない.
local function setup_keymaps(bufnr)
  for _, k in ipairs(KEYMAPS) do
    -- rhs が関数のとき Neovim は lhs を引数に呼ぶので、bufnr を渡すための
    -- クロージャを rhs() が返す形にしている（KEYMAPS の q は close_list そのもの不可）.
    map.set('n', k.lhs, k.rhs(bufnr), {
      buf = bufnr,
      desc = 'buffer: ' .. k.desc,
      remap = k.remap == true,
      silent = k.silent == true,
    })
  end
end

map.set('n', '<leader>b', function()
  local win_id, list_buf = float_win.Create_floating_Window({ footer = "'?' open keymap in cmdline." })
  if win_id == false then
    return
  end
  -- Undo を記録しないようにする
  -- この設定無しだと `u` を押したときに表示内容が消えてしまう
  vim.bo.undolevels = -1
  -- 一覧は毎回作り直すので残さない運用. 閉じた時点で wipe する.
  vim.bo[list_buf].bufhidden = 'wipe'
  list.buf = list_buf
  render(list_buf)
  setup_keymaps(list_buf)
end)

