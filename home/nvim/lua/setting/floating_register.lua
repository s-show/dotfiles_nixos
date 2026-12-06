-- fd コマンドでカレントディレクトリのファイルリストを作成してフローティングで開いて操作する.

local float_win = require('util.floating_window')

local api = vim.api
local map = vim.keymap
local fn = vim.fn

local LEVEL = vim.log.levels

-- lint 対策で `warn()` を `_warn()` に変更している
local function _warn(msg)
  vim.notify('dir: ' .. msg, LEVEL.WARN)
end

local function fail(msg)
  vim.notify('dir: ' .. msg, LEVEL.ERROR)
end

-- レジスタ一覧バッファを閉じる. bufhidden='wipe' なのでウィンドウから外れた時点で wipe される.
-- 以前の unload=true は :bunload 相当で wipe しないため, name のない loaded=0 の幽霊を残した.
---@param bufnr integer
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

--- カーソル行のレジスタの値を無名レジスタにヤンクする.
---@param bufnr integer
local function yank_and_close(bufnr)
  local line = string.sub(api.nvim_get_current_line(), 4)
  if line == '' then
    fail('ヤンクする文字列がありません')
    return
  end
  fn.setreg('"', line)
  close_dir(bufnr)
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
    lhs = '<CR>',
    desc = 'レジスタの値をヤンクして閉じる（一覧バッファを wipe）',
    rhs = function(b)
      return function() yank_and_close(b) end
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
  vim.notify(table.concat(lines, '\n'))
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

map.set('n', '<leader>r', function()
  local vim_registers = {
    '"',
    '0',
    '1',
    '2',
    '3',
    '4',
    '5',
    '6',
    '7',
    '8',
    '9',
    'a',
    'b',
    'c',
    'd',
    'e',
    'f',
    'g',
    'h',
    'i',
    'j',
    'k',
    'l',
    'm',
    'n',
    'o',
    'p',
    'q',
    'r',
    's',
    't',
    'u',
    'v',
    'w',
    'x',
    'y',
    'z',
    '-',
    '.',
    ':',
    '#',
    '%',
    '/',
    '=',
  }
  local win_id, list_buf = float_win.Create_floating_Window({ footer = "'?' open keymap in cmdline." })
  if win_id ~= false then
    -- Undo を記録しないようにする
    -- この設定無しだと `u` を押したときに表示内容が消えてしまう
    vim.bo.undolevels = -1
    -- 一覧は毎回作り直すので残さない運用. 閉じた時点で wipe する.
    vim.bo[list_buf].bufhidden = 'wipe'
    local reg_list = {}
    for _, value in ipairs(vim_registers) do
      local ok, reg_info = pcall(fn.getreg, value, true, true)
      if not ok or type(reg_info) ~= 'table' then
        reg_info = {}
      end
      -- 行末 NL を落とし、NUL(0x00) は NL に戻す。複数行は ⏎ で連結して1行表示。
      local preview = table.concat(
        vim.tbl_map(function(l)
          return (l:gsub('%z', '\n'):gsub('\n$', ''))
        end, reg_info),
        ' ⏎ '
      )
      table.insert(reg_list, ('%s: %s'):format(value, preview))
    end
    if #reg_list > 0 then
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      vim.api.nvim_buf_set_text(0, row - 1, col, row - 1, col, reg_list)
    end
    setup_keymaps(list_buf)
  end
end)
