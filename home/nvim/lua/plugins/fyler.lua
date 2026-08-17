return {
  {
    "A7Lavinraj/fyler.nvim",
    dependencies = { "nvim-mini/mini.icons" },
    branch = "stable", -- Use stable branch for production
    lazy = false,      -- Necessary for `use_as_default_explorer` to work properly
    opts = {
      extensions = {
        git = { enabled = true }
      },
      integrations = {
        icon = 'mini_icons'
      },
      -- NOTE: v2 では `views.finder` は廃止され、kind ごとの設定は `kind_presets` に移動した。
      -- この設定は `keys` で `Fyler kind=floating` のみ使うため floating に集約している。
      kind_presets = {
        floating = {
          border = "rounded",
          win_opts = {
            cursorline = true
          },
          mappings = {
            n = {
              ["."] = {
                action = 'toggle_ui',
                args = { 'hidden_items' },
              },
              ["|"] = { disabled = true },
              ["^"] = { disabled = true },
              ["<c-s>"] = {
                action = 'select',
                args = { split = true }
              },
              ["<c-v>"] = {
                action = 'select',
                args = { vsplit = true }
              },
              -- 旧実装の「カーソルノードの親が表示中ルートなら上の階層へ、それ以外は親を折りたたむ」
              -- を v2 API (parse_cursor_line / visit / shrink) に移植したもの。
              -- 旧内部関数 (cursor_node_entry, files:find_parent, files.trie, exec_action) は
              -- v2 で全て廃止されている。
              ["<C-h>"] = {
                action = function(self)
                  local node = require('fyler.finder').parse_cursor_line(self)
                  if not node then
                    return
                  end
                  -- ルート行では何もしない（旧 n_collapse_node と同様）
                  if node.path == self.state.pseudo_root_path then
                    return
                  end
                  local parent_path = require('fyler.lib.path').to_dirname(node.path)
                  if parent_path == self.state.pseudo_root_path then
                    -- 親が表示中ルート → 上の階層へ移動
                    self:visit({ parent = true })
                  else
                    -- それ以外 → 親ノードを折りたたむ
                    self:shrink({ parent = true })
                  end
                end,
              },
              -- 旧 `n_goto_parent` / `n_collapse_node` の移植（<C-h> と同じロジック）:
              -- カーソルノードの親が表示中ルートなら上の階層へ、それ以外は親を折りたたむ
              ["<left>"] = {
                action = function(self)
                  local node = require('fyler.finder').parse_cursor_line(self)
                  if not node then
                    return
                  end
                  -- ルート行では何もしない（旧 n_collapse_node と同様）
                  if node.path == self.state.pseudo_root_path then
                    return
                  end
                  local parent_path = require('fyler.lib.path').to_dirname(node.path)
                  if parent_path == self.state.pseudo_root_path then
                    -- 親が表示中ルート → 上の階層へ移動
                    self:visit({ parent = true })
                  else
                    -- それ以外 → 親ノードを折りたたむ
                    self:shrink({ parent = true })
                  end
                end,
              },
              -- 旧 `n_select` の移植: ディレクトリは展開/折りたたみトグル、ファイルは前のウィンドウで開く
              ["<right>"] = {
                action = function(self)
                  local node = require('fyler.finder').parse_cursor_line(self)
                  if not node then
                    return
                  end
                  if node.type == 'directory' or node.type == 'file' then
                    self:select()
                  end
                end,
              },
              ["<C-p>"] = {
                action = function(self)
                  local node = require('fyler.finder').parse_cursor_line(self)
                  if not node then
                    return
                  end
                  local stat = vim.uv.fs_stat(node.path)
                  if not stat then
                    return
                  end
                  if stat.size == 0 then
                    vim.print("empty file.")
                    return
                  end
                  local buf = vim.api.nvim_create_buf(false, true)
                  local lines = vim.fn.readfile(node.path)
                  vim.api.nvim_buf_set_lines(buf, 0, -1, false, lines)

                  -- fyler のフローティングウィンドウの情報を取得
                  local current_win = vim.api.nvim_get_current_win()
                  local win_config = vim.api.nvim_win_get_config(current_win)

                  local opts = {
                    relative = "editor",
                    -- プレビュー画面は fyler のフローティングウィンドウの高さなどを基準に表示する
                    width = math.floor(win_config.width / 2),
                    height = math.floor(win_config.height),
                    row = math.floor(win_config.row),
                    col = math.floor(win_config.col + win_config.width / 2),
                    border = "rounded"
                  }
                  vim.api.nvim_open_win(buf, true, opts)
                  vim.keymap.set('n', 'q', '<cmd>close<CR>', {
                    buffer = buf,
                    silent = true,
                    nowait = true,
                  })
                  vim.keymap.set('n', '<C-p>', '<cmd>close<CR>', {
                    buffer = buf,
                    silent = true,
                    nowait = true,
                  })
                end,
              },
            }
          }
        }
      },
      ui = {
        hidden_items = {
          switches = { 'dotfiles' }
        }
      }
    },
    keys = {
      { "-", "<Cmd>Fyler kind=floating<Cr>", desc = "Open Fyler View" },
    }
  }
}
