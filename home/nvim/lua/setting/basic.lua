-- Esc 二連打で検索でヒットした箇所のハイライトを消去する
vim.keymap.set('n', '<ESC><ESC>', '<Cmd>nohlsearch<CR>',
{ silent = true }
)

-- set help file language
vim.opt.helplang = 'ja'

-- built in completion
vim.opt.autocomplete = true
vim.opt.autocompletedelay = 200
-- ポップアップメニューに罫線を追加
vim.opt.pumborder = 'rounded'
vim.opt.winborder = 'rounded'
vim.opt.complete = '.^5,d^5,o^10,t^5,f'
vim.opt.completeopt = { 'menu', 'menuone', 'noinsert',  'popup' } -- popupを入れると候補の説明がプレビューされる

-- 補完ポップアップを MIN_CHARS 文字以上入力してから表示する
-- 'autocomplete' には文字数の閾値を設定するオプションがない (時間指定の autocompletedelay のみ)
-- https://github.com/vim/vim/issues/19570
-- 文字挿入「前」の InsertCharPre で判定することで、ちょうど MIN_CHARS 文字目で表示される。
-- 手動補完 (<C-x><C-o> など) は 'autocomplete' の on/off に影響されないため従来通り使える。
local COMPLETION_MIN_CHARS = 2
local completion_au_group = vim.api.nvim_create_augroup('CompletionMinChars', { clear = true })
-- カーソル直前 (任意で次の文字を含めた) のキーワード長を返す
local function completion_keyword_len(next_char)
  local col = vim.api.nvim_win_get_cursor(0)[2] + 1
  local before = vim.api.nvim_get_current_line():sub(1, col) .. (next_char or '')
  return #vim.fn.matchstr(before, [[\k\+$]]) -- iskeyword 基準
end
vim.api.nvim_create_autocmd('InsertEnter', {
  group = completion_au_group,
  desc = 'InsertEnter 時点でキーワードが MIN_CHARS 文字未満なら autocomplete を抑止',
  callback = function()
    vim.opt.autocomplete = completion_keyword_len() >= COMPLETION_MIN_CHARS
  end,
})
vim.api.nvim_create_autocmd('InsertCharPre', {
  group = completion_au_group,
  desc = '挿入予定の文字を含めたキーワード長で autocomplete の on/off を切り替え',
  callback = function()
    vim.opt.autocomplete = completion_keyword_len(vim.v.char) >= COMPLETION_MIN_CHARS
  end,
})

-- HACK: ドキュメントポップアップに無理やりボーダーを付ける
-- 現状 winborder や completeopt=popup だけではドキュメントfloatのボーダーを制御できない
-- https://github.com/neovim/neovim/issues/38248
-- 将来的に completepopup オプション等が実装されればこのワークアラウンドは不要になる
local orignal_complete_set = vim.api.nvim__complete_set
vim.api.nvim__complete_set = function(...)
  local result = orignal_complete_set(...)
  if result and result.winid then
    pcall(vim.api.nvim_win_set_config, result.winid, { border = 'rounded' })
  end
  return result
end

-- `w`や`q`などのコマンドをコマンド履歴に残さないようにする設定
vim.api.nvim_create_autocmd("ModeChanged", {
  pattern = "c:*",
  -- group = utils.augroup,
  callback = function()
    local cmd = vim.fn.histget(":", -1)
    if cmd == "x" or cmd == "xa" or cmd:match("^w?q?a?!?$") then
      vim.fn.histdel(":", -1)
    end
  end,
  desc = "Not record 'w', 'q' etc command in command_history"
})

-- コマンド履歴の保存件数を1000件にする
vim.opt.history = 1000

vim.opt.autoread = true

-- カーソル下の単語をハイライトする
-- https://zenn.dev/itmammoth/articles/e6d84bc346c78a#1.-%E3%82%AB%E3%83%BC%E3%82%BD%E3%83%AB%E4%B8%8B%E3%81%AE%E5%8D%98%E8%AA%9E%E3%82%92%E3%83%8F%E3%82%A4%E3%83%A9%E3%82%A4%E3%83%88%E3%81%99%E3%82%8B 参照
vim.keymap.set('n', '<space><space>', function()
  vim.fn.setreg('/', vim.fn.expand('<cword>'))
  vim.opt.hlsearch = true
end,
{ desc = "Highlight word under cursor" }
)

-- カーソル下の単語のヘルプを開く
-- vim.cmd.help(vim.fn.expand('<cword>')) を rhs に直接設定すると
-- なぜかエラーになるので、コールバック関数で呼び出している。
vim.keymap.set('n', '<leader>H',
  function()
    vim.cmd [[echon '']]
    local pcall_result, _ = pcall(vim.cmd.help, vim.fn.expand('<cword>'))
    if pcall_result ~= true then
      vim.notify('keyword not found in help.', vim.log.levels.WARN)
    end
  end,
{ desc = 'Open help under the cursor' }
)

-- `K` をタイプするとカーソル下のキーワードのヘルプを表示
-- ヘルプ画面でも使用可能
vim.opt_global.keywordprg = ':help'

-- カーソルが行頭/末にあるとき、カーソルキー、BackSpaceキー、スペースキーで前/次行に移動しないようにする。
vim.opt.whichwrap = ""

-- コマンドラインの実行結果を新しいバッファに追記するコマンドを作成
-- https://www.reddit.com/r/neovim/comments/zhweuc/whats_a_fast_way_to_load_the_output_of_a_command/ を参考に作成
vim.api.nvim_create_user_command('Redir', function(ctx)
  local _, function_return = pcall(vim.fn.execute, ctx.args)
  vim.cmd('new')
  vim.api.nvim_buf_set_lines(0, 0, -1, false, vim.split(function_return, '\n', { plain = true }))
  vim.opt_local.modified = false
end, { nargs = '+', complete = 'command' })

-- ヤンクした箇所をハイライトする
vim.api.nvim_create_autocmd("TextYankPost", {
  pattern = "*",
  callback = function()
    if vim.v.event.operator == "y" then
      vim.hl.on_yank({ timeout = 300 })
    end
  end,
  desc = 'Highlight yank strings',
})

-- Vim/Neovimをquitするときに特殊ウィンドウを一気に閉じる
-- https://zenn.dev/vim_jp/articles/ff6cd224fab0c7
vim.api.nvim_create_autocmd('QuitPre', {
  callback = function()
    -- 現在のウィンドウ番号を取得
    local current_win = vim.api.nvim_get_current_win()
    -- すべてのウィンドウをループして調べる
    for _, win in ipairs(vim.api.nvim_list_wins()) do
      -- カレント以外を調査
      if win ~= current_win then
        local buf = vim.api.nvim_win_get_buf(win)
        -- buftypeが空文字（通常のバッファ）があればループ終了
        if vim.bo[buf].buftype == '' then
          return
        end
      end
    end
    -- ここまで来たらカレント以外がすべて特殊ウィンドウということなので
    -- カレント以外をすべて閉じる
    vim.cmd.only({ bang = true })
    -- この後、ウィンドウ1つの状態でquitが実行されるので、Vimが終了する
  end,
  desc = 'Close all special buffers and quit Neovim',
})

vim.keymap.set('x', '<C-a>', function ()
  local line = vim.fn.getline('.')
  local col = line:match('^%s*()') or 1
  vim.fn.cursor(vim.fn.line('.'), col - 1)
end, { desc = '先頭非空白文字まで選択' })
vim.keymap.set('x', '<C-e>', function ()
  local line = vim.fn.getline('.')
  vim.fn.cursor(vim.fn.line('.'), #line)
end, { desc = '行末まで選択' })
vim.keymap.set('x', 'v', function ()
  local mode = vim.api.nvim_get_mode().mode
  if mode == 'v' then
    vim.api.nvim_input('V')
  elseif mode == 'V' then
    vim.api.nvim_input('<Esc>')
    vim.api.nvim_input('v')
  end
end)
