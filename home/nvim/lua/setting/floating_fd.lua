-- fd コマンドでカレントディレクトリのファイルリストを作成してフローティングで開いて操作する.

local float_win = require('util.floating_window')
local fd = require('util.quickfix_preview.search')
local cmdwin = require('util.cmdwin')

local api = vim.api
local map = vim.keymap
local fn = vim.fn

local LEVEL = vim.log.levels

local function warn(msg)
  vim.notify('dir: ' .. msg, LEVEL.WARN)
end

local function fail(msg)
  vim.notify('dir: ' .. msg, LEVEL.ERROR)
end

--- 絶対パスに正規化する.
-- fnamemodify(x, ':p') はディレクトリなら末尾に "/" を付けるため,
-- そのまま連結や ':t' に渡すと dest が空文字になる (dir の貼り付けが全滅する).
---@param path string
---@return string
local function abspath(path)
  local abs = fn.fnamemodify(path, ':p')
  if #abs > 1 and abs:sub(-1) == '/' then
    abs = abs:sub(1, -2)
  end
  return abs
end

-- [[一覧カーソル行の解釈]]

--- カーソル行を一覧エントリとして解釈する.
---@return { path: string, is_dir: boolean }? @行が空/存在しないパスなら nil
local function cursor_entry()
  local line = api.nvim_get_current_line()
  if line == '' then
    return nil
  end
  local is_dir = line:sub(-1) == '/'
  local raw = (is_dir and line:sub(1, -2) or line):gsub('%z', '\n')
  if raw == '' then
    return nil
  end
  local path = abspath(raw)
  local isdir = fn.isdirectory(path) == 1
  if not isdir and fn.filereadable(path) == 0 then
    return nil
  end
  return { path = path, is_dir = isdir }
end

--- 操作対象のパスを返す. 使えないエントリなら理由を通知して nil.
---@param op string 通知文に載せるキー名
---@param need_file? boolean true ならディレクトリ行を弾く
local function target(op, need_file)
  local entry = cursor_entry()
  if not entry then
    warn(('%s: カーソル行が読み取れないか、存在しないパスです'):format(op))
    return nil
  end
  if need_file and entry.is_dir then
    warn(('%s: ディレクトリには使えません（<CR> で開けます）'):format(op))
    return nil
  end
  return entry.path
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
---@param file? string 分割してできた新ウィンドウで開くファイル.
---   省略すると現バッファが複製され, 一覧バッファを閉じるときに両方のウィンドウが閉じる.
---@return integer? 新 window ID. 作られなければ nil.
local function split(winid, vertical, file)
  if winid == 0 then
    warn(('[dir.split] 対象ウィンドウが見つかりません: %s'):format(vim.inspect(winid)))
    return nil
  end
  local command = (vertical and 'vsplit' or 'split') .. (file and (' ' .. fn.fnameescape(file)) or '')
  local before_win_list = window_set()
  -- 第3引数 true = silent: 画面を書き換えず, 現ウィンドウとカーソル位置を維持する
  fn.win_execute(winid, command, true)
  -- 分割前後の window ID 集合の差分が新しいウィンドウ (既存ウィンドウの ID は不変)
  for _, win in ipairs(api.nvim_list_wins()) do
    if not before_win_list[win] then
      return win
    end
  end
  vim.notify('[dir.split] 新しいウィンドウが作られませんでした (switchbuf 等で既存ウィンドウに移動した可能性)',
    LEVEL.DEBUG)
  return nil
end

-- 現在ウィンドウを移動せず、winid に file を開く
local function open_in_win(file, winid)
  local buf = fn.bufadd(file)
  fn.bufload(buf)
  api.nvim_win_set_buf(winid, buf)
  vim.bo[buf].buflisted = true
end

-- fd 一覧バッファを閉じる. bufhidden='wipe' なのでウィンドウから外れた時点で wipe される.
-- 以前の unload=true は :bunload 相当で wipe しないため, name のない loaded=0 の幽霊を残した.
local function close_dir(bufnr)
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
end

-- 一覧を開く先のウィンドウ. 単一ウィンドウのとき winnr('#') は 0 で,
-- win_getid(0) も 0 なので、そのままでは split() が拒绝して zo/zv/zs が無反応になる.
local function target_win()
  local id = fn.win_getid(fn.winnr('#'))
  return id ~= 0 and id or api.nvim_get_current_win()
end

-- 現在カーソル上のファイルを Previous_window に開き、dir バッファを閉じる
local function open_and_close(bufnr)
  local file = target('zo', true)
  if not file then
    return
  end
  open_in_win(file, target_win())
  close_dir(bufnr)
end

-- 選択したファイルを垂直/水平分割したウィンドウで開く
local function split_open_and_close(bufnr, vertical)
  local op = vertical and 'zv' or 'zs'
  -- 分割前に弾く. 分割後に abort すると空ウィンドウが残る.
  local file = target(op, true)
  if not file then
    return
  end
  -- 開くファイルを split に渡すので, 新ウィンドウには一覧バッファが乗らない.
  local new_win_id = split(target_win(), vertical, file)
  if not new_win_id then
    return
  end
  close_dir(bufnr)
  api.nvim_set_current_win(new_win_id)
end

local function open_entry(bufnr)
  local entry = cursor_entry()
  if not entry then
    warn('<CR>: カーソル行が読み取れないか、存在しないパスです')
    return
  end
  open_and_close(bufnr)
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
      return function() close_dir(b) end
    end,
  },
  {
    lhs = 'zo',
    desc = '開いて一覧を閉じる',
    rhs = function(b)
      return function() open_and_close(b) end
    end,
  },
  {
    lhs = 'zv',
    desc = '垂直分割で開いて一覧を閉じる',
    rhs = function(b)
      return function() split_open_and_close(b, true) end
    end,
  },
  {
    lhs = 'zs',
    desc = '水平分割で開いて一覧を閉じる',
    rhs = function(b)
      return function() split_open_and_close(b, false) end
    end,
  },
  {
    lhs = '<CR>',
    desc = 'ファイルを開いて一覧を閉じる',
    rhs = function(b)
      return function() open_entry(b) end
    end,
  },
  {
    lhs = '/',
    desc = '絞り込み曖昧検索',
    rhs = function(b)
      return cmdwin.cmdline_fuzzy_search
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
    -- クロージャを rhs() が返す形にしている（KEYMAPS の q は close_dir そのもの不可）.
    map.set('n', k.lhs, k.rhs(bufnr), {
      buf = bufnr,
      desc = 'dir: ' .. k.desc,
      remap = k.remap == true,
      silent = k.silent == true,
    })
  end
end

map.set('n', '<leader>f', function()
  local win_id, list_buf = float_win.Create_floating_Window({ footer = "'?' open keymap in cmdline." })
  if win_id ~= false then
    -- Undo を記録しないようにする
    -- この設定無しだと `u` を押したときに表示内容が消えてしまう
    vim.bo.undolevels = -1
    -- 一覧は毎回作り直すので残さない運用. 閉じた時点で wipe する.
    vim.bo[list_buf].bufhidden = 'wipe'
    local file_list = fd.get_files('.')
    if file_list ~= nil then
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      vim.api.nvim_buf_set_text(
        0,
        row - 1,
        col,
        row - 1,
        col,
        file_list
      )
    end
    setup_keymaps(list_buf)
  end
end)
