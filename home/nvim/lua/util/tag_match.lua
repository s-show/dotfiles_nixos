-- タグ文字列の判定ユーティリティ
-- [Cmd] / [Dialog] / [Msg] / [Pager] のいずれかを含む文字列かを調べる。

local TAGS = { '[Cmd]', '[Dialog]', '[Msg]', '[Pager]' }

-- @param s 対象文字列
-- @return タグを含むなら true
local function has_tag(s)
  if type(s) ~= 'string' then
    return false
  end
  for _, tag in ipairs(TAGS) do
    -- 第4引数 true でプレーン検索なので [ ] を正規表現として扱わない
    if string.find(s, tag, 1, true) then
      return true
    end
  end
  return false
end

-- @param s 対象文字列
-- @return 最初にマッチしたタグ、なければ nil
local function match_tag(s)
  if type(s) ~= 'string' then
    return nil
  end
  for _, tag in ipairs(TAGS) do
    if string.find(s, tag, 1, true) then
      return tag
    end
  end
  return nil
end

-- @param s 対象文字列
-- @param pos マッチ位置 {開始, 終了}、なければ nil
local function tag_position(s)
  if type(s) ~= 'string' then
    return nil
  end
  for _, tag in ipairs(TAGS) do
    local start, finish = string.find(s, tag, 1, true)
    if start then
      return { start = start, finish = finish }
    end
  end
  return nil
end

return {
  TAGS = TAGS,
  has_tag = has_tag,
  match_tag = match_tag,
  tag_position = tag_position,
}
