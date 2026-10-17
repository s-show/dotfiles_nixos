-- upstream (nvim-lspconfig) の lua_ls に対する上書き。
-- vim.lsp.config('lua_ls', {...}) と return の両方で定義していたが、
-- after/lsp/<name>.lua は return した table が upstream とマージされるだけでよい。
---@type vim.lsp.Config
return {
  cmd = { 'lua-language-server' },
  filetypes = { 'lua' },
  root_markers = {
    '.luarc.json',
    '.luarc.jsonc',
    '.luacheckrc',
    '.stylua.toml',
    'stylua.toml',
    'selene.toml',
    'selene.yml',
    '.git',
  },
  on_init = function(client)
    if client.workspace_folders then
      local path = client.workspace_folders[1].name
      if
        path ~= vim.fn.stdpath('config')
        and (vim.uv.fs_stat(path .. '/.luarc.json') or vim.uv.fs_stat(path .. '/.luarc.jsonc'))
      then
        return
      end
    end

    client.config.settings.Lua = vim.tbl_deep_extend('force', client.config.settings.Lua, {
      runtime = {
        -- 使う Lua のバージョン (Neovim ならほぼ LuaJIT)
        version = 'LuaJIT',
        -- Neovim と同じ方法で Lua モジュールを探す
        -- (see `:h lua-module-load`)
        path = {
          'lua/?.lua',
          'lua/?/init.lua',
        },
      },
      -- Neovim の runtime ファイルを言語サーバーに認識させる
      workspace = {
        checkThirdParty = false,
        library = {
          vim.env.VIMRUNTIME
          -- 必要ならここに追加パスを足す
          -- '${3rd}/luv/library'
          -- '${3rd}/busted/library'
        }
        -- 'runtimepath' 全体を使う方法（遅くなるため自分の設定には不向き）。
        -- library = vim.api.nvim_get_runtime_file('', true),
      }
    })
  end,
  settings = {
    Lua = {
      semantic = {
        enable = false,
      },
      -- ファイル内の単語を補完候補にしない。
      -- lua_ls は非 ASCII 文字を単語構成文字として扱うため、日本語コメントでは
      -- 次の ASCII 文字までの文章全体が 1 語になり、skkelua で入力した語を含む
      -- 文章が丸ごと補完候補に出てしまう
      -- completion = {
      --   showWord = 'Disable',
      -- },
    },
  },
}
