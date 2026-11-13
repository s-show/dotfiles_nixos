--=======================================================================================
--リーダーキー設定
--=======================================================================================
vim.g.mapleader = " "

--=======================================================================================
-- カーソル操作系
--=======================================================================================
vim.keymap.set('n', '<Up>', 'gk')
vim.keymap.set('n', '<Down>', 'gj')
vim.opt.whichwrap:append {
  ['<'] = true,
  ['>'] = true,
  ['['] = true,
  [']'] = true,
  h = true,
  l = true,
}
vim.cmd('source ~/.config/nvim/lua/setting/keymapping.vim')
-- インサートモードで←・→移動した際に Undo block を中断させないための設定
-- [Insertモードでも気軽に←・→したい | Atusy's blog](https://blog.atusy.net/2023/03/03/horizontal-arrows-on-insert/)
vim.keymap.set('i', '<Left>', '<C-G>U<Left>')
vim.keymap.set('i', '<Right>', '<C-G>U<Right>')

-- Ctrl-d/u の移動をジャンプリストに追加しない
-- [Vim/Neovimでjumplistに影響を与えず<C-f>,<C-b>などの中規模移動を行う](https://zenn.dev/nikekukuri/articles/6201c27ba12985)
vim.keymap.set({ 'n', 'v' }, '<C-d>', '<Cmd>keepjumps normal! <C-d><CR>')
vim.keymap.set({ 'n', 'v' }, '<C-u>', '<Cmd>keepjumps normal! <C-u><CR>')
vim.keymap.set({ 'n', 'v' }, '}', '<Cmd>keepjumps normal! }<CR>')
vim.keymap.set({ 'n', 'v' }, '{', '<Cmd>keepjumps normal! {<CR>')

--=======================================================================================
-- ファイル操作系
--=======================================================================================
-- <leader>ww で保存
vim.keymap.set('n', '<leader>ww', "<Cmd>update<CR>")
-- <leader>o でファイル履歴を開く
vim.keymap.set('n', '<leader>o', '<Cmd>browse oldfiles<CR>', { desc = 'open oldfiles' })

--=======================================================================================
-- ウィンドウ操作系
--=======================================================================================
-- space-w-[vsjkhlc=]でウィンドウの分割・移動・リサイズ・クローズを実行
-- モード、キー、コマンドをまとめて管理
local keymaps = {
  -- ノーマルモードのウィンドウ操作
  { mode = 'n', key = '<leader>wv', cmd = '<Cmd>wincmd v<CR>' },
  { mode = 'n', key = '<leader>ws', cmd = '<Cmd>wincmd s<CR>' },
  { mode = 'n', key = '<leader>wj', cmd = '<Cmd>wincmd j<CR>' },
  { mode = 'n', key = '<leader>wk', cmd = '<Cmd>wincmd k<CR>' },
  { mode = 'n', key = '<leader>wh', cmd = '<Cmd>wincmd h<CR>' },
  { mode = 'n', key = '<leader>wl', cmd = '<Cmd>wincmd l<CR>' },
  { mode = 'n', key = '<leader>wc', cmd = '<Cmd>wincmd c<CR>' },

  -- ノーマルモードのタブ操作
  { mode = 'n', key = '<leader>tl', cmd = '<Cmd>tabnext<CR>' },
  { mode = 'n', key = '<leader>th', cmd = '<Cmd>tabprevious<CR>' },
  { mode = 'n', key = '<leader>tn', cmd = '<Cmd>tabnew<CR>' },

  -- ターミナルモードのキーマップ
  { mode = 't', key = '<C-g>h',     cmd = '<C-\\><C-n><C-w>h' },
  { mode = 't', key = '<C-g>j',     cmd = '<C-\\><C-n><C-w>j' },
  { mode = 't', key = '<C-g>k',     cmd = '<C-\\><C-n><C-w>k' },
  { mode = 't', key = '<C-g>l',     cmd = '<C-\\><C-n><C-w>l' },
  { mode = 't', key = '<C-g>tl',    cmd = '<Cmd>tabnext<CR>' },
  { mode = 't', key = '<C-g>th',    cmd = '<Cmd>tabprevious<CR>' },
  { mode = 't', key = '<C-g>tn',    cmd = '<Cmd>tabnew<CR>' },
}
-- まとめて設定
for _, mapping in ipairs(keymaps) do
  vim.keymap.set(mapping.mode, mapping.key, mapping.cmd, { silent = true })
end

-- タブが2つ以上あればタブを順番に選択し、タブが1つならターミナルタブを開く
vim.keymap.set('n', '<leader>tt', function()
    if #vim.api.nvim_list_tabpages() >= 2 then
      vim.cmd('tabnext')
    else
      vim.api.nvim_exec2('tabnew', { output = true })
      vim.api.nvim_exec2('terminal', { output = true })
    end
  end,
  {
    silent = true,
    desc = 'create terminal tab || tab cycle.'
  }
)

-- H/LとPageUp/PageDownを共存させる設定
-- https://blog.atusy.net/2024/05/29/vim-hl-enhanced/ を改変
-- Hのマッピング（条件分岐あり）
vim.keymap.set('n', 'H',
  function()
    if vim.fn.line('.') == vim.fn.line('w0') then
      return '<PageUp>H'
    else
      return 'H'
    end
  end,
  {
    expr = true,
    desc = 'H to H and PageUp'
  }
)
-- Lのマッピング（条件分岐あり）
vim.keymap.set('n', 'L',
  function()
    if vim.fn.line('.') == vim.fn.line('w$') then
      return '<PageDown>Lzb'
    else
      return 'L'
    end
  end,
  {
    expr = true,
    desc = 'L to L and PageDown'
  }
)
-- Gのマッピング（条件分岐あり）
vim.keymap.set('n', 'G',
  function()
    if vim.fn.line('.') == vim.fn.line('w$') then
      return '<C-o>'
    else
      return 'G'
    end
  end,
  {
    expr = true,
    desc = 'G to G or Ctrl-o'
  }
)

-- [Vimでz連打でカーソル行を画面中央・上・下に移動させる](https://zenn.dev/vim_jp/articles/67ec77641af3f2) を Lua に書き直し
vim.keymap.set('n', 'zz', 'zz<Plug>(z1)', { desc = "multiple z type 'recenter-top-bottom'" })
vim.keymap.set('n', '<Plug>(z1)z', 'zt<plug>(z2)')
vim.keymap.set('n', '<Plug>(z2)z', 'zb<Plug>(z3)')
vim.keymap.set('n', '<Plug>(z3)z', 'zz<Plug>(z1)')

-- <C-g> を LSP のキーマップのプレフィックスに割り当てた代わりに <C-g> 連打をオリジナルの <C-g> に割り当て
vim.keymap.set('n', '<C-g><C-g>', '<Cmd>file<CR>', {
  desc = 'Alternative <C-g>',
})

--=======================================================================================
-- ターミナル操作系
--=======================================================================================
vim.keymap.set('t', '<C-]>', '<C-\\><C-n>')

--=======================================================================================
-- 編集系
--=======================================================================================
-- jj -> Escape
-- j を押したら直ちに j を入力し、続けて j を押せば Escape を発行する
-- jj の手前で undo ブロックを区切る
vim.keymap.set('i', 'j', 'j<Plug>(g)', { desc = "jj -> Escape" })
vim.keymap.set('i', '<Plug>(g)j', '<BS><Esc>')
vim.keymap.set('i', '<Plug>(g)', '<Nop>')

-- 挿入モードでEmacsライクの左右移動
vim.keymap.set("i", "<C-b>", "<C-g>U<Left>")
vim.keymap.set("i", "<C-f>", "<C-g>U<Right>")

-- 大文字の Y で行末までヤンク
vim.keymap.set('n', 'Y', 'y$', { silent = true })

-- 大文字の U でリドゥ
vim.keymap.set('n', 'U', '<c-r>', { silent = true })

-- Visual コピー時にカーソル位置を保存
vim.keymap.set('x', 'y', 'mzy`z', { silent = true })

-- 大文字の X で行末まで削除
vim.keymap.set('n', 'X', '"_D$', { silent = true })

-- Visual <, >で連続してインデントを操作
vim.keymap.set('x', '<', '<gv', { silent = true })
vim.keymap.set('x', '>', '>gv', { silent = true })

-- 直前・直後の空行に飛ぶ
vim.keymap.set('n', 'f<CR>', function ()
  vim.cmd('normal! }')
end)
vim.keymap.set('n', 'F<CR>', function ()
  vim.cmd('normal! {')
end)

-- 行選択でも複数行への挿入を可能にする
vim.keymap.set( "v", "A",
  function()
    if vim.fn.mode(0) == "V" then
      return "<C-v>0o$A"
    else
      return "A"
    end
  end,
  {
    expr = true,
    desc = "行選択モードでも複数行に挿入できる A",
  }
)

-- 選択モードで行頭まで選択
vim.keymap.set('x', '<C-a>', function()
  local line = vim.fn.getline('.')
  local col = line:match('^%s*()') or 1
  vim.fn.cursor(vim.fn.line('.'), col - 1)
end, { desc = '先頭非空白文字まで選択' })
-- 選択モードで行末まで選択
vim.keymap.set('x', '<C-e>', function()
  local line = vim.fn.getline('.')
  vim.fn.cursor(vim.fn.line('.'), #line)
end, { desc = '行末まで選択' })
-- `v` 二連打で行選択に移行
vim.keymap.set('x', 'v', function()
  local mode = vim.api.nvim_get_mode().mode
  if mode == 'v' then
    vim.api.nvim_input('V')
  elseif mode == 'V' then
    vim.api.nvim_input('<Esc>')
    vim.api.nvim_input('v')
  end
end)

--=======================================================================================
-- tmux 操作系
--=======================================================================================
-- local tmux_operate = require('util.operate_tmux')
-- vim.keymap.set("n", "<M-u>", function() tmux_operate.scroll_src_pane('C-u') end, { desc = "scroll tmux pane(up)" })
-- vim.keymap.set("n", "<M-d>", function() tmux_operate.scroll_src_pane('C-d') end, { desc = "scroll tmux pane(down)" })
-- vim.keymap.set("n", "<M-j>", function() tmux_operate.scroll_src_pane('j') end, { desc = "scroll tmux pane(up)" })
-- vim.keymap.set("n", "<M-k>", function() tmux_operate.scroll_src_pane('k') end, { desc = "scroll tmux pane(down)" })
-- vim.keymap.set("n", "<M-e>", function() tmux_operate.scroll_src_pane('C-e') end, { desc = "scroll tmux pane(up)" })
-- vim.keymap.set("n", "<M-y>", function() tmux_operate.scroll_src_pane('C-y') end, { desc = "scroll tmux pane(down)" })
