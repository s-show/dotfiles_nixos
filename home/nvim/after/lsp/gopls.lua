-- upstream (nvim-lspconfig) の gopls に対する上書き。
-- cmd / filetypes / root_markers は upstream の既定値を継承する。

---@type vim.lsp.Config
return {
  settings = {
    gopls = {
      gofumpt = true,
      staticcheck = true,
      semanticTokens = true,
      usePlaceholders = true,
      completeUnimported = true,
      analyses = {
        unusedparams = true,
        shadow = true,
        nilness = true,
        unusedwrite = true,
        useany = true,
      },
      hints = {
        assignVariableTypes = true,
        compositeLiteralFields = true,
        compositeLiteralTypes = true,
        constantValues = true,
        functionTypeParameters = true,
        parameterNames = true,
        rangeVariableTypes = true,
      },
    },
  },
  on_attach = function(client, bufnr)
    if client:supports_method('textDocument/codeLens') then
      local codelens_group = vim.api.nvim_create_augroup('gopls_codelens_' .. bufnr, { clear = true })
      vim.api.nvim_create_autocmd({ 'BufEnter', 'CursorHold', 'InsertLeave' }, {
        group = codelens_group,
        buffer = bufnr,
        callback = function()
          vim.lsp.codelens.refresh({ bufnr = bufnr })
        end,
      })
      vim.lsp.codelens.refresh({ bufnr = bufnr })
    end

    -- 保存前に import 整理とフォーマットを同期実行する
    local format_group = vim.api.nvim_create_augroup('gopls_format_on_save_' .. bufnr, { clear = true })
    vim.api.nvim_create_autocmd('BufWritePre', {
      group = format_group,
      buffer = bufnr,
      callback = function()
        if client:is_stopped() then
          return
        end
        local params = vim.lsp.util.make_range_params(0, client.offset_encoding)
        params.textDocument = vim.lsp.util.make_text_document_params(bufnr)
        params.context = { only = { 'source.organizeImports' } }
        local result = vim.lsp.buf_request_sync(bufnr, 'textDocument/codeAction', params, 1000)
        for _, res in pairs(result or {}) do
          for _, r in pairs(res.result or {}) do
            if r.edit then
              vim.lsp.util.apply_workspace_edit(r.edit, client.offset_encoding)
            end
            if r.command then
              local cmd = type(r.command) == 'table' and r.command or r
              client:exec_cmd(cmd, { bufnr = bufnr })
            end
          end
        end
        vim.lsp.buf.format({ bufnr = bufnr, async = false })
      end,
    })
  end,
}
