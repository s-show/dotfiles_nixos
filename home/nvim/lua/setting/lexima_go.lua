local rules = {
  -- func ␣ → func |() {}  （メソッドなら続けて (r *T) を打てばよい）
  {
    char = '<Space>',
    at = [[^\s*func\%#]],
    input = ' ',
    input_after = '() {}',
    filetype = 'go',
  },

  -- go/defer func( → go func() {|}()
  {
    char = '(',
    at = [[^\s*\(go\|defer\)\s\+func\%#]],
    input = '() {',
    input_after = '}()',
    filetype = 'go',
  },

  -- iferr␣ → if err != nil {\n  |\n}
  {
    char = '<Space>',
    at = [[^\s*iferr\%#]],
    input = '<C-w>if err != nil {<CR>',
    input_after = '<CR>}',
    filetype = 'go',
  },
}
for _, r in ipairs(rules) do
  vim.fn['lexima#add_rule'](r)
end
