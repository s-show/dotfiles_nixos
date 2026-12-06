-- upstream (nvim-lspconfig) の lua_ls に対する上書き。
-- vim.lsp.config('lua_ls', {...}) と return の両方で定義していたが、
-- after/lsp/<name>.lua は return した table が upstream とマージされるだけでよい。

-- Neovim 既定の publishDiagnostics ハンドラ (後でラップして使う)。
-- after/lsp はプラグイン読み込み後に読されるため、ここではまだ組み込みの実体が入っている。
local publish_diagnostics = vim.lsp.handlers['textDocument/publishDiagnostics']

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
          vim.env.VIMRUNTIME,
          -- 必要ならここに追加パスを足す
          -- '${3rd}/luv/library'
          -- '${3rd}/busted/library'
        },
        -- 'runtimepath' 全体を使う方法（遅くなるため自分の設定には不向き）。
        -- library = vim.api.nvim_get_runtime_file('', true),
      },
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
      completion = {
        showWord = 'Disable',
      },
    },
  },
  -- workspace 診断で「診断を入れるためだけ」のバッファを作らせない。
  -- Neovim 既定のハンドラは publishDiagnostics の URI を vim.fn.bufadd() でバッファに
  -- 解決するため、開いていないファイルが `:ls!` に loaded=0 listed=0 で残る (実測 5 件)。
  -- 開いていないファイル分は diagnostics を空にして流すので、
  -- 開いているファイル自身の診断はそのまま残る (実測: 幽霊 0 件 / 診断 1 件)。
  -- 注意: settings.Lua.diagnostics.workspaceDelay = -1 や workspaceEvent = 'None' は
  -- 開いているファイルの診断まで止まるため使わない (実測: 診断 0 件になった)。
  handlers = {
    ['textDocument/publishDiagnostics'] = function(err, result, ctx, config)
      local fname = result and result.uri and vim.uri_to_fname(result.uri)
      if fname and vim.fn.bufloaded(fname) ~= 1 then
        result = { uri = result.uri, diagnostics = {} }
      end
      return publish_diagnostics(err, result, ctx, config)
    end,
  },
}
