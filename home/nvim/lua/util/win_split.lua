-- lua模块名: util.win_split
-- 現在ウィンドウ「以外」のウィンドウを垂直/水平分割する.
-- Neovim の win_execute() を使い, フォーカスを移動せずに対象ウィンドウだけを割る.
local M = {}

-- target の指定方法
--   数値 N          : N 番目のウィンドウ (1始まり, winnr() と同じ)
--   'h'|'j'|'k'|'l' : 現ウィンドウからその方向のウィンドウ
--   'prev'          : 直前にいたウィンドウ (winnr('#'))
--   'last'          : 最後のウィンドウ (winnr('$'))
--   nil             : 現ウィンドウ
-- @param target number|string|nil 対象ウィンドウ指定.
-- @return number|nil window ID. 見つからなければ nil.
local function resolve(target)
  if target == nil then
    return vim.api.nvim_get_current_win()
  end
  if type(target) == 'number' then
    if target < 1 or target > vim.fn.winnr('$') then
      return nil
    end
    return vim.fn.win_getid(target)
  end
  if target == 'prev' then
    return vim.fn.win_getid(vim.fn.winnr('#'))
  end
  if target == 'last' then
    return vim.fn.win_getid(vim.fn.winnr('$'))
  end
  if target:match('^[hjkl]$') then
    return vim.fn.win_getid(vim.fn.winnr(target))
  end
  return nil
end

--- 現在のウィンドウ ID 集合を集合 (table) として返す.
-- @return table<number, true> window ID をキーにした集合.
local function window_set()
  local set = {}
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    set[win] = true
  end
  return set
end

--- 対象ウィンドウを分割する.
-- @param target number|string|nil 対象ウィンドウ (resolve() を参照).
-- @param opts table|nil
--   .vertical = true なら :vsplit, false なら :split (既定: true)
--   .where    = 'left'|'top'(現ウィンドウ側) | 'right'|'bottom'(反対側) | 'topleft'|'botright'
--   .buf      = 分割してできた新ウィンドウで開くもの. 数値ならバッファ番号,
--               文字列なら 'edit foo.txt' のようなコマンド文字列.
--   .guard    = true なら対象が現ウィンドウと同じときに何もしない (方向指定用).
-- @return number|nil 分割してできた**新しいウィンドウの window ID**.
--   分割しなかった (対象が見つからない / guard で止めた / 'switchbuf' により
--   既存ウィンドウに移動しただけ) 場合は nil.
function M.split(target, opts)
  opts = opts or {}
  local id = resolve(target)
  if id == nil then
    vim.notify(
      ('[win_split] 対象ウィンドウが見つかりません: %s'):format(vim.inspect(target)),
      vim.log.levels.WARN
    )
    return nil
  end
  if opts.guard and id == vim.api.nvim_get_current_win() then
    return nil
  end
  local mod = ({
    left = 'aboveleft',
    top = 'aboveleft',
    right = 'belowright',
    bottom = 'belowright',
    topleft = 'topleft',
    botright = 'botright',
  })[opts.where or 'left']
  local arg = opts.buf
  if type(arg) == 'number' then
    arg = 'buffer ' .. arg
  end
  local cmd = table.concat({ mod, opts.vertical and 'vsplit' or 'split', arg or '' }, ' ')
  local before = window_set()
  -- 第3引数 true = silent: 画面を書き換えず, 現ウィンドウとカーソル位置を維持する
  vim.fn.win_execute(id, cmd, true)
  -- 分割前後の window ID 集合の差分が新しいウィンドウ (既存ウィンドウの ID は不変)
  for _, win in ipairs(vim.api.nvim_list_wins()) do
    if not before[win] then
      return win
    end
  end
  vim.notify(
    '[win_split] 新しいウィンドウが作られませんでした (switchbuf 等で既存ウィンドウに移動した可能性)',
    vim.log.levels.DEBUG
  )
  return nil
end

return M
