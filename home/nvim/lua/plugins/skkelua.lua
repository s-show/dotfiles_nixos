return {
  {
    "https://github.com/s-show/skkelua.nvim",
    config = function()
      -- <Tab>/<S-Tab> を skkelua のバッファローカルマップ (:lmap) から外す。
      -- デフォルトの mappedKeys には含まれており、状態別キーマップで
      -- passThrough (変換中は反応なし) になるため、グローバルな <Tab> <expr>
      -- マッピング (lua/lsp/init.lua: pum 表示中は <C-y> で候補確定) が
      -- 隠蔽されてビルトイン補完候補を <Tab> で選べない問題への対処。
      -- 代償: pum が非表示の状態 (通常のかな入力中、pum 表示の
      -- autocompletedelay 200ms 前など) で <Tab> を押すと生 tab が挿入され、
      -- pre-edit との不一致で状態がリセットされる。
      local mapped_keys = vim.tbl_filter(function(k)
        return k ~= "<Tab>" and k ~= "<S-Tab>"
      end, require("skkelua").get_default_mapped_keys())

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
        },
        keepMode = true,              -- 無効化しても入力モードを保持する
        keepState = true,             -- Insert モードを抜けても skklua の状態を保存する
        eggLikeNewline = true,        -- 変換中の `<CR>` で確定のみ行う
        pureSpace = false,            -- Space を変換に使う
        setUndoPoint = true,          -- 変換 1 回を独立した undo 単位にする
        registerConvertResult = true, -- カタカナ変換等の結果をユーザー辞書に登録する
        indicator = {
          alwaysShown = false, -- false なら skkelua 有効時のみ表示
          border = "rounded", -- nvim_open_win の border
          -- (nil なら枠なし。'winborder' は適用しない)
        },
      })

      vim.keymap.set({ "i", "c" }, "<C-j>", "<Plug>(skkelua-toggle)")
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
        ["jj"] = "escape", -- 機能名を指定
      })

      -- インサートモードに入るとかな入力モードになる設定。
      -- プログラミングでは邪魔なのでコメントアウト
      -- require("skkelua").enable_persistent_mode()

      require("skkelua").initialize()
    end,
  }
}
