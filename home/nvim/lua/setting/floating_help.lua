-- フローティングでヘルプタグのリストを開く.

local float_win = require('util.floating_window')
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

-- 一覧バッファを閉じる. bufhidden='wipe' なのでウィンドウから外れた時点で wipe される.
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
local function open_help_and_close(bufnr)
  local line = api.nvim_get_current_line()
  if line == '' then
    fail('ヤンクする文字列がありません')
    return
  end
  vim.cmd.help({ args = { line } })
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
    desc = 'ヘルプを開いて閉じる（一覧バッファを wipe）',
    rhs = function(b)
      return function() open_help_and_close(b) end
    end,
  },
  {
    lhs = '/',
    desc = '絞り込み曖昧検索',
    rhs = function()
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

local function get_help_tags()
  local items = {}
  local seen = {}

  local langs = { en = true }
  for _, lang in ipairs(vim.opt.helplang:get()) do
    langs[lang] = true
  end

  for _, path in ipairs(vim.fn.globpath(
    vim.o.runtimepath, "doc/tags*", true, true
  )) do
    local name = vim.fn.fnamemodify(path, ":t")
    local lang = name == "tags" and "en"
        or name:match("^tags%-(..)$")

    if lang and langs[lang] and vim.fn.filereadable(path) == 1 then
      local dir = vim.fn.fnamemodify(path, ":h")

      for _, line in ipairs(vim.fn.readfile(path)) do
        local tag, file, command =
            line:match("^([^\t]+)\t([^\t]+)\t(.+)$")

        if tag and not tag:match("^!_TAG_") and not seen[tag] then
          seen[tag] = true
          items[#items + 1] = {
            tag = tag,
            file = dir .. "/" .. file,
            command = command,
          }
        end
      end
    end
  end

  return items
end

map.set('n', '<leader>h', function()
  local win_id, list_buf = float_win.Create_floating_Window({ footer = "'?' open keymap in cmdline." })
  if win_id ~= false then
    -- Undo を記録しないようにする
    -- この設定無しだと `u` を押したときに表示内容が消えてしまう
    vim.bo.undolevels = -1
    -- 一覧は毎回作り直すので残さない運用. 閉じた時点で wipe する.
    vim.bo[list_buf].bufhidden = 'wipe'
    local helptags = vim.tbl_map(function(item)
      return item.tag
    end, get_help_tags())
    if #helptags > 0 then
      local row, col = unpack(vim.api.nvim_win_get_cursor(0))
      vim.api.nvim_buf_set_text(
        0,
        row - 1,
        col,
        row - 1,
        col,
        helptags
      )
    end
    api.nvim_win_set_cursor(win_id, { 1, 0 })
    setup_keymaps(list_buf)
  end
end)
