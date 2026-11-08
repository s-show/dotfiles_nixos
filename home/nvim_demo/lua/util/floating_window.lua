local M = {}

local function isInteger(v)
  return type(v) == "number"
    and v == math.floor(v)        -- NaN は自己比較で false になるのでここで除外される
    and math.abs(v) ~= math.huge  -- ±inf を除外
end

local function validate_window_args(args)
  -- チェック順を保つため配列で定義
  local rules = {
    { name = "width",  value = args.width,  max = vim.o.columns, label = "window width"   },
    { name = "height", value = args.height, max = vim.o.lines,   label = "window lines"   },
    { name = "row",    value = args.row,    max = vim.o.lines,   label = "window lines"   },
    { name = "col",    value = args.col,    max = vim.o.columns, label = "window columns" },
  }

  local function fail(msg)
    vim.notify(msg, vim.log.levels.ERROR)
    return false
  end

  -- 1) 整数チェック
  for _, r in ipairs(rules) do
    if r.value ~= nil and not isInteger(r.value) then
      return fail(("Argument %s accepts integers only."):format(r.name))
    end
  end

  -- 2) 負数・上限チェック
  for _, r in ipairs(rules) do
    if r.value ~= nil then
      if r.value < 0 then
        return fail(("Argument %s must not be negative."):format(r.name))
      end
      if r.value > r.max then
        return fail(("Argument %s exceeds %s."):format(r.name, r.label))
      end
    end
  end

  -- 3) 文字列チェック (`''` と `nil` は許容する)
  local string_args = {
    { name = "title",  value = args.title },
    { name = "footer", value = args.footer },
  }
  for _, r in ipairs(string_args) do
    if r.value ~= nil and type(r.value) ~= "string" then
      return fail(("Argument %s accepts strings only."):format(r.name))
    end
  end

  return true
end

--- フローティングウィンドウを作成する関数
-- function M.Create_floating_Window(width, height, row, col, title, footer)
function M.Create_floating_Window(args)
  args = args or {}
  local width = args.width
  local height = args.height
  local row = args.row
  local col = args.col
  local title = args.title
  local footer = args.footer
  local result = validate_window_args({
    width = width,
    height = height,
    row = row,
    col = col,
    title = title,
    footer = footer,
  })
  if result ~= true then
    return false
  end


  -- 幅と高さ計算
  width = width or math.floor(vim.o.columns / 2)
  height = height or math.floor(vim.o.lines / 2)

  -- 位置計算
  row = row or math.floor(vim.o.lines / 4)
  col = col or math.floor(vim.o.columns / 4)

  -- タイトルとフッター設定
  title = title or ''
  footer = footer or ''

  local opts = {
    relative = "editor",
    row = row,
    col = col,
    width = width,
    height = height,
    style = "minimal",
    title = title,
    footer = footer
  }

  -- バッファとウィンドウの生成
  local floating_buf = vim.api.nvim_create_buf(false, true)
  local floating_win_id = vim.api.nvim_open_win(floating_buf, true, opts)

  return floating_win_id, floating_buf
end

return M
