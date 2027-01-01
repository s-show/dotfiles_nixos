_: {
  programs.fish = {
    enable = true;

    interactiveShellInit = ''
      set -U fish_greeting ""

      set -gx EDITOR nvim
      set -gx TLDR_LANGUAGE ja
      # SOPS シークレットはシェル起動時に読み込む（env.zsh と同じ仕組み）
      for f in OPENROUTER_API_KEY OPENAI_API_KEY CEREBRAS_API_KEY GEMINI_API_KEY BRAVE_SEARCH_API_KEY GITHUB_MCP_PAT EXA_API_KEY
        if test -r /run/secrets/$f
          set -gx $f (cat /run/secrets/$f)
        end
      end
    '';

    functions = {
      notify-send = ''
        if test -n "$WSL_NOTIFY_SEND"
          "$WSL_NOTIFY_SEND" --category "$WSL_DISTRO_NAME" $argv
        else
          echo "Error: WSL_NOTIFY_SEND not set" >&2
          return 1
        end
      '';

      _current_branch = ''
        git symbolic-ref --short HEAD
      '';

      ghq-fzf-cd = ''
        set -l selected (ghq list --full-path | fzf --prompt="Repository> ")
        if test -n "$selected"
          set -l escaped (string escape --style=script $selected)
          commandline -- "cd $escaped"
          commandline -f execute
        else
          commandline -f repaint
        end
      '';

      # zeno の preprompt は次の空プロンプトに自動挿入するが、fish に line-init フックがないため
      # 簡易版：^xp で保存・解除、^xs で手動挿入（差異を記録。不満なら廃止に倒す）
      preprompt = ''
        set -l prefix (string join " " $argv)
        if test -n "$prefix"
          set -g __fish_preprompt $prefix
        else
          set -e __fish_preprompt
        end
        commandline -f repaint
      '';

      preprompt-toggle = ''
        set -l buf (commandline)
        if test -n "$buf"
          preprompt "$buf "
          commandline -- ""
        else
          preprompt
        end
      '';

      preprompt-insert = ''
        set -q __fish_preprompt; and commandline -- "$__fish_preprompt"
        commandline -f repaint
      '';

      fish_right_prompt = ''
        set -q __fish_preprompt; and echo "[$__fish_preprompt]"
      '';

      fish_user_key_bindings = ''
        bind \c] ghq-fzf-cd
        bind \cxp preprompt-toggle
        bind \cxs preprompt-insert
      '';
    };

    # snippets.ts の19件を移植。{{...}} プレースホルダは setCursor の % マーカーで再現する
    shellAbbrs = {
      gs = "git status --short --branch";
      gm = {
        expansion = "git commit -m \"%\"";
        setCursor = "%";
      };
      gc = {
        expansion = "git clone %";
        setCursor = "%";
      };
      gl = "git log --graph --decorate";
      # zeno は `git checkout ` の後のみ展開するが、fish の --command は git の引位置ならどこでも展開する（差を記録）
      B = {
        command = "git";
        function = "_current_branch";
      };
      ls = {
        expansion = "eza --icons always --long --git %";
        setCursor = "%";
      };
      ll = {
        expansion = "eza --icons always --long --all --git %";
        setCursor = "%";
      };
      tree = {
        expansion = "eza --icons always --classify always --tree %";
        setCursor = "%";
      };
      zb = "zellij --layout ~/.config/zellij/layouts/layout_vertical.kdl";
      # zeno は直前にテキストが必須だが、fish は行どこでも展開する（差を記録）
      null = {
        expansion = ">/dev/null 2>&1";
        position = "anywhere";
      };
      mkdir = {
        expansion = "mkdir -p %";
        setCursor = "%";
      };
      za = "zellij attach";
      nbe = "nb edit";
      nbl = "nb ls";
      nbla = "nb ls --all";
      nbg = {
        expansion = "rg '%' '\$(nb notebooks current --path)'";
        setCursor = "%";
      };
      nbs = "nb sync";
      ssh = "/mnt/c/Windows/System32/OpenSSH/ssh.exe";
      ssh-add = "/mnt/c/Windows/System32/OpenSSH/ssh-add.exe";
    };
  };
}
