-- LSP が attach したバッファのキーマップ。
-- `<C-g>` を LSP プレフィックスにしている（`<C-g><C-g>` 自体は
-- setting/keymapping.lua で :file に割り当て済み）。

vim.api.nvim_create_autocmd('LspAttach', {
  group = vim.api.nvim_create_augroup('lsp_keymaps', { clear = true }),
  callback = function(args)
    local bufnr = args.buf

    ---@param lhs string
    ---@param rhs function|string
    ---@param desc string
    local function map(lhs, rhs, desc)
      vim.keymap.set('n', lhs, rhs, { buffer = bufnr, noremap = true, silent = true, desc = desc })
    end

    -- LSP クライアントによって `K` がマップされたりされなかったりするので、
    -- 有無を確認してから削除する（未マップの削除は E31 になる）。
    -- maparg() の 5 番目の引数 (bufnr) は削除されているためバッファのキーマップを見る。
    for _, key in ipairs(vim.api.nvim_buf_get_keymap(bufnr, 'n')) do
      if key.lhs == 'K' then
        vim.api.nvim_buf_del_keymap(bufnr, 'n', 'K')
        break
      end
    end

    map('<C-g>d', function()
      vim.lsp.buf.definition()
      vim.schedule(function()
        vim.cmd('normal! zz')
      end)
    end, 'Go to definition')
    -- 定義をその場で確認する。自作の preview_location 版（同期リクエスト +
    -- 1 件だけ表示、タイムアウト 1000ms）ではなく snacks の picker を使う。
    map('<C-g>p', function()
      Snacks.picker.lsp_definitions()
    end, 'Peek definition')
    map('<C-g>h', function()
      vim.lsp.buf.hover({ border = 'rounded' })
    end, 'Show hover information')
    map('<C-g>i', vim.lsp.buf.implementation, 'Go to implementation')
    map('<C-g>s', function()
      vim.lsp.buf.signature_help({ border = 'rounded' })
    end, 'Show signature help')
    map('<C-g>n', vim.lsp.buf.rename, 'Rename symbol')
    map('<C-g>a', vim.lsp.buf.code_action, 'Code action')
    map('<C-g>r', vim.lsp.buf.references, 'Show references')
    map('<C-g>x', vim.diagnostic.open_float, 'Show diagnostic')
    map('<C-g>[', function()
      vim.diagnostic.jump({ count = -1 })
    end, 'Previous diagnostic')
    map('<C-g>]', function()
      vim.diagnostic.jump({ count = 1 })
    end, 'Next diagnostic')
    map('<C-g>f', function()
      vim.lsp.buf.format({ bufnr = bufnr })
    end, 'Format buffer')
    map('<C-g>t', vim.lsp.buf.type_definition, 'Go to type definition')
    map('<C-g>w', vim.lsp.buf.workspace_symbol, 'Workspace symbols')
    map('<C-g>l', vim.lsp.codelens.run, 'Run CodeLens')
    map('<C-g>ci', vim.lsp.buf.incoming_calls, 'Call hierarchy (incoming)')
    map('<C-g>co', vim.lsp.buf.outgoing_calls, 'Call hierarchy (outgoing)')

    -- 補完。Neovim 内蔵の vim.lsp.completion を使う
    -- (setting/basic.lua で autocomplete / completeopt を設定済み)。
    vim.keymap.set('i', '<c-space>', vim.lsp.completion.get, { desc = 'Trigger LSP completion' })
    -- popup 表示中に Tab で採用する。LspAttach ごとに定義していたが、
    -- buffer 指定が無いため実質グローバルになっていた。意図どおりバッファ局所にする。
    -- <CR> は lexima の全体共通マッピングに任せる（バッファ局所に定義すると
    -- 改行ルールが呼ばれなくなる）。
    vim.keymap.set(
      'i',
      '<Tab>',
      function()
        return vim.fn.pumvisible() == 1 and '<C-y>' or '<Tab>'
      end,
      { expr = true, buffer = bufnr }
    )

    local client = vim.lsp.get_client_by_id(args.data.client_id)
    if client and client:supports_method('textDocument/completion') then
      vim.lsp.completion.enable(true, client.id, bufnr, { autotrigger = true })
    end
    -- Typescript 等の型情報を Inlay Hints で表示する
    if client and client.server_capabilities.inlayHintProvider then
      vim.lsp.inlay_hint.enable(true, { bufnr = bufnr })
    end
  end,
})
