local cmdwin = require('util.cmdwin')

-- cmdwin の高さを 10行に設定
vim.opt.cmdwinheight = 10

vim.api.nvim_create_autocmd(
  { 'CmdwinEnter' },
  {
    callback = function()
      vim.keymap.set('n', 'q', '<Cmd>close<CR>', { buffer = true })
      -- コマンドライン曖昧検索
      vim.keymap.set('n', '/', cmdwin.cmdline_fuzzy_search, {
        buffer = true,
        desc = 'Fuzzy search with command line'
      })
      -- このキーマップがあると `<Esc>` による復元処理がワンテンポ遅くなるので一時的に削除する
      pcall(vim.keymap.del, 'n', '<Esc><Esc>')
      -- <Esc> で検索結果を破棄してコマンド履歴を復元する
      vim.keymap.set('n', '<Esc>', function()
        local buf = vim.api.nvim_get_current_buf()
        local original = vim.b.cmdwin_original_lines
        if original then
          vim.api.nvim_buf_set_lines(buf, 0, -1, false, original)
          vim.b.cmdwin_original_lines = nil
          vim.cmd('normal! G')
        end
      end, { buffer = true, desc = 'restore command history.' })
    end
  }
)

vim.api.nvim_create_autocmd(
  { 'CmdwinLeave' },
  {
    callback = function()
      pcall(vim.keymap.del, 'n', 'q')
      pcall(vim.keymap.del, 'n', '/')
      pcall(vim.keymap.del, 'n', '<Esc>')
      vim.keymap.set('n', '<ESC><ESC>', '<Cmd>nohlsearch<CR>', { silent = true })
    end
  }
)
