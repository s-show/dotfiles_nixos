return {
  {
    "https://github.com/s-show/skkelua.nvim",
    config = function()
      require("skkelua").config({
        mappedKeys = mapped_keys,
        globalDictionaries = {
          vim.fn["expand"]('~/.config/nvim/skk_dict/SKK-JISYO.L'),
          vim.fn["expand"]('~/.config/nvim/skk_dict/SKK-JISYO.geo'),
          vim.fn["expand"]('~/.config/nvim/skk_dict/SKK-JISYO.jinmei'),
          vim.fn["expand"]('~/.config/nvim/skk_dict/SKK-JISYO.law'),
        },
        completion = {
          enabled = true,             -- 変換候補を補完メニューに表示する機能をオン
          insertOnSelect = false,     -- 候補にフォーカスした時点では本文に挿入しない
          deferOkuri = false,         -- 送り仮名確定でも自動変換せず、第一候補を自動選択する
          abbrevWithSpace = false     -- abbrev 入力でアルファベットの前に半角スペースを追加しない
        },
        keepMode = true,              -- 無効化しても入力モードを保持する
        keepState = true,             -- Insert モードを抜けても skklua の状態を保存する
        eggLikeNewline = true,        -- 変換中の `<CR>` で確定のみ行う
        pureSpace = false,            -- Space を変換に使う
        setUndoPoint = true,          -- 変換 1 回を独立した undo 単位にする
        registerConvertResult = true, -- カタカナ変換等の結果をユーザー辞書に登録する
        indicator = {
          alwaysShown = false,        -- false なら skkelua 有効時のみ表示
          fadeOutMs = 1000,           -- インジケーターの表示時間を1秒に設定
          border = "rounded",         -- nvim_open_win の border
          -- (nil なら枠なし。'winborder' は適用しない)
        },
      })

      -- Ctrl-j で skkelua を有効化 & カナ入力をかな入力に切り替え
      vim.keymap.set({ "i", "c" }, "<C-j>", function()
        local mode = require('skkelua').mode()
        if mode == '' then
          require("skkelua").handle("enable")
        elseif mode == 'kata' then
          require("skkelua").handle("handleKey", { ["function"] = "hirakana" })
        end
      end, { expr = true })

      -- ctrl-e でキャンセルする
      vim.keymap.set("i", "<C-e>", function()
        local phase = require("skkelua").phase()
        if vim.tbl_contains(
              { "input:okurinasi", "input:okuriari", "henkan" }, phase)
        then
          require("skkelua").handle("handleKey", { ["function"] = "escape" })
          return ""
        end
        return "<C-e>"
      end, { expr = true })

      -- 「かな変換テーブル」に `jj` を `escape` に変換するルールを追加
      require("skkelua").register_kanatable("rom", {
        ["jj"]  = "escape", -- 機能名を指定
        -- 丸数字
        -- ref: https://ja.wikipedia.org/wiki/丸数字
        ['z0']  = { '⓪', '' },
        ['z1']  = { '①', '' },
        ['z2']  = { '②', '' },
        ['z3']  = { '③', '' },
        ['z4']  = { '④', '' },
        ['z5']  = { '⑤', '' },
        ['z6']  = { '⑥', '' },
        ['z7']  = { '⑦', '' },
        ['z8']  = { '⑧', '' },
        ['z9']  = { '⑨', '' },
        ['z10'] = { '⑩', '' },
      })
      -- 全角英数字モードのかなテーブルを指定するには "rom" ではなく "zen" を指定する
      require("skkelua").register_kanatable("zen", {
        [" "] = { "　", "" },
      })

      -- SKK のモードを lnvim-lualine/lualine.nvim に表示する
      -- https://github.com/nvim-lualine/lualine.nvim/discussions/1017 を参考に実装した
      -- skkelua 無効化（`l` キーのオフ含む）の前に直前の skkelua の状態をグローバル変数に格納
      -- このイベントは `skkelua-mode-changed` の前に発生する
      vim.api.nvim_create_autocmd('User', {
        pattern = { 'skkelua-disable-pre' },
        callback = function()
          local mode = require('skkelua').mode()
          if mode == 'hira' then
            vim.g.skk_mode = 'SKK off(ひら)'
          elseif mode == 'kata' then
            vim.g.skk_mode = 'SKK off(カタ)'
          elseif mode == 'hankata' then
            vim.g.skk_mode = 'SKK off(半角)'
          elseif mode == 'zenkaku' then
            vim.g.skk_mode = 'SKK off(全角)'
          else
            vim.g.skk_mode = '(SKK off)'
          end
        end
      })
      -- イベントは skkelua のモード切り替えの度に発生する
      -- このイベントは `skkelua-disable-pre` の後に発生する
      vim.api.nvim_create_autocmd('User', {
        pattern = { 'skkelua-mode-changed' },
        callback = function()
          local lualine_require = require("lualine_require")
          local modules = lualine_require.lazy_require({ config_module = "lualine.config" })

          local current_config = modules.config_module.get_config()

          local function get_skk_mode()
            local mode = require('skkelua').mode()
            if mode == 'hira' then
              return [[ひらがな]]
            elseif mode == 'kata' then
              return [[カタカナ]]
            elseif mode == 'hankata' then
              return [[半角ｶﾅ]]
            elseif mode == 'zenkaku' then
              return [[全角英数字]]
            else
              return [[SKK off]]
            end
          end

          current_config.sections.lualine_x = { get_skk_mode, 'encoding', { 'fileformat', icons_enabled = true, symbols = { unix = 'LF', dow = 'CRLF', mac = 'CR' } },
            'filetype' }
          require("lualine").setup(current_config)
        end
      })
      -- このイベントは `skkelua-mode-changed` の後に発生する
      -- このイベントの前に `status.mode = ""` が実行されて skkelua が強制的にオフになる。
      vim.api.nvim_create_autocmd('User', {
        pattern = { 'skkelua-disable-post' },
        callback = function()
          local lualine_require = require("lualine_require")
          local modules = lualine_require.lazy_require({ config_module = "lualine.config" })

          local current_config = modules.config_module.get_config()
          local function get_skk_mode()
            return vim.g.skk_mode
          end

          current_config.sections.lualine_x = { get_skk_mode, 'encoding', { 'fileformat', icons_enabled = true, symbols = { unix = 'LF', dow = 'CRLF', mac = 'CR' } },
            'filetype' }
          require("lualine").setup(current_config)
        end
      })

      -- 設定ファイルを読み込んだ時点で初期化することですぐに使えるようにしている
      require("skkelua").initialize()
    end,
  }
}
