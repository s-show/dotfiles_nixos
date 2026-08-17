{ config, pkgs, lib, inputs, ... }:

let
  # Common Neovim wrapper arguments
  commonWrapperArgs = {
    wrapRc = false;
    wrapperArgs = [
      "--suffix"
      "LD_LIBRARY_PATH"
      ":"
      "${pkgs.stdenv.cc.cc.lib}/lib"
    ];
  };
  # Neovim source packages
  neovim-sources = {
    # Nightly version from overlay
    nightly = pkgs.neovim-unwrapped;
  };

  # Neovim nightly version from overlay
  neovim-nightly = pkgs.wrapNeovimUnstable neovim-sources.nightly commonWrapperArgs;

  # wsl-notify-send パッケージをインポート
  wsl-notify-send = import ./home/packages/wsl-notify-send.nix { inherit pkgs lib; };

  # kakehashi をインポート
  # kakehashi = import ./home/packages/kakehashi.nix { inherit pkgs lib; };

  # tmux-pane-tree をインポート（nixpkgs 未収載のため自前でパッケージ化）
  tmux-pane-tree = import ./home/packages/tmux-pane-tree.nix { inherit pkgs lib; };

  # tmux-toggle-scratch をインポート（nixpkgs 未収載のため自前でパッケージ化）
  tmux-toggle-scratch = import ./home/packages/tmux-toggle-scratch.nix { inherit pkgs lib; };

  # tmux-pane-tree のエージェント連携フック用ラッパー
  #
  # プラグイン同梱の install-agent-hooks.sh は使わない。あれは tmux 設定を読む
  # たびに実行され、(1) 各エージェントの設定ファイルのバックアップが毎回増える
  # (2) フックのコマンドにストアパスを直書きするためプラグイン更新で古い
  # エントリが残り GC で壊れる、という問題があるため。
  # 代わりに PATH 上の安定した名前を各エージェントの設定から呼ぶ。
  tmux-pane-tree-hooks =
    let
      hooksDir = "${tmux-pane-tree}/share/tmux-plugins/tmux-pane-tree/scripts/features/hooks";
      mkHook =
        app:
        pkgs.writeShellScriptBin "tmux_pane_tree_hook_${app}" ''
          exec "${hooksDir}/hook-${app}.sh" "$@"
        '';
    in
    pkgs.symlinkJoin {
      name = "tmux-pane-tree-hooks";
      paths = map mkHook [
        "claude"
        "codex"
        "opencode"
        "pi"
      ];
    };

  # tmux-toggle-scratch の F12 ワークアラウンド用ラッパー
  # show-scratch-popup.bash は $BASH_SOURCE から自分の位置を求めて helper.bash を
  # source するため、シンボリックリンク経由では読み込みに失敗する。
  # 絶対パスで exec するラッパーを PATH に置いて tmux.conf から名前で呼ぶ
  # （ストアパスを tmux.conf に書かずに済ませるため）
  show-scratch-popup = pkgs.writeShellScriptBin "show_scratch_popup" ''
    exec "${tmux-toggle-scratch}/share/tmux-plugins/tmux-toggle-scratch/scripts/show-scratch-popup.bash" "$@"
  '';

  # tmux プラグインの読み込みリスト
  # ストアパスを tmux.conf に直接書くと nixpkgs 更新に追従できず、
  # GC で参照先が消えると読み込みに失敗するため、
  # 読み込み行だけを Nix で生成して tmux.conf から source-file する

  # エントリポイントが実行可能なシェルスクリプトのプラグイン（TPM 標準の形式）
  tmuxPluginsToRun = (with pkgs.tmuxPlugins; [
    tmux-nova
    continuum
    resurrect
    tmux-which-key
    tmux-fzf
  ]) ++ [ tmux-toggle-scratch ];

  # エントリポイントが tmux の設定ファイルであるプラグイン
  # run-shell では実行できない（126 で失敗する）ため source-file で読み込む。
  # tmux-pane-tree は自身の位置を #{d:current_file} で解決しており、
  # これは source-file 経由でないと正しく設定されない
  tmuxPluginsToSource = [ tmux-pane-tree ];

  # User configuration constants
  username = "s-show";
  homeDirectory = "/home/${username}";
  stateVersion = "25.05";
  mkDotfileSymlink = path: config.lib.file.mkOutOfStoreSymlink "${homeDirectory}/.dotfiles/${path}";
in
{
  # Home Manager configuration
  home = {
    inherit username homeDirectory stateVersion;

    # Packages organized by category
    packages = with pkgs; [
      # Core utilities
      wget
      pkgs.file
      unzip
      jq
      nkf

      # Development tools
      gh
      fd
      bat
      tig
      eza
      ripgrep
      cargo
      zig
      go
      deno
      nix-direnv
      age
      sops
      nodejs_24
      # node2nix
      # nodePkgs."vscode-languageserver-protocol-3.17.5"
      delta
      ghq
      zoxide
      cheat
      tldr
      duf
      dust
      procs
      broot
      yazi
      betterleaks
      git-filter-repo

      # Shell and terminal
      starship
      nb
      superfile
      sheldon
      tmux
      tmuxPlugins.continuum
      tmuxPlugins.resurrect
      tmuxPlugins.tmux-which-key
      tmuxPlugins.tmux-fzf
      tmuxPlugins.tmux-nova
      # tmux-toggle-scratch は nixpkgs 未収載のため home/packages/ で定義し、
      # tmuxPluginsToRun 経由で読み込む。F12 ワークアラウンド用のラッパーのみ PATH に置く
      show-scratch-popup
      # tmux_pane_tree_hook_{claude,codex,opencode,pi} を PATH に置く
      tmux-pane-tree-hooks
      # zellij
      herdr

      # Programming languages and runtimes
      lua51Packages.luarocks-nix
      libgcc
      gnumake
      gcc

      # Language servers and formatters
      lua-language-server
      vim-language-server
      # vscode-langservers-extracted
      nixd
      nixfmt
      bash-language-server
      kdlfmt

      # tree-sitter
      tree-sitter

      # Media and display
      libsixel
      timg
      chafa
      vhs

      # Fonts
      nerd-fonts.jetbrains-mono
      notonoto

      # Neovim packages
      neovim-nightly # nvim コマンドで nightly 版を起動

      # misc tools
      wsl-notify-send

      # AI coding tools
      # inputs.serena.packages.${pkgs.system}.default
      inputs.llm-agents.packages.${pkgs.system}.codex
      inputs.llm-agents.packages.${pkgs.system}.claude-code
      inputs.llm-agents.packages.${pkgs.system}.gemini-cli
      inputs.llm-agents.packages.${pkgs.system}.pi
      # inputs.llm-agents.packages.${pkgs.system}.opencode
      inputs.rtk-nixpkgs.legacyPackages.${pkgs.system}.rtk
      inputs.self.packages.${pkgs.system}.graphify

      # Path to windows App
      (pkgs.writeShellScriptBin "clip.exe" ''
        /mnt/c/windows/System32/clip.exe "$@"
      '')
      (pkgs.writeShellScriptBin "explorer.exe" ''
        /mnt/c/windows/explorer.exe "$@"
      '')
    ];
  };

  # Enable Home Manager
  programs.home-manager.enable = true;

  # Dotfiles management
  home.file = {
    # App
    ".config/starship.toml".source = mkDotfileSymlink "home/starship.toml";
    ".config/superfile".source = mkDotfileSymlink "home/superfile";
    ".config/tmux/tmux.conf".source = mkDotfileSymlink "home/tmux/tmux.conf";
    # tmux.conf から source-file される。ストアパスは Nix が解決するため
    # プラグイン更新に自動追従し、この世代が GC ルートになるので消えない
    ".config/tmux/plugins.conf".text = ''
      # このファイルは home.nix が生成しています。直接編集しないでください。
      # 読み込むプラグインの追加・削除は home.nix の
      # tmuxPluginsToRun / tmuxPluginsToSource で行います。
      # プラグインの設定 (set -g @...) は tmux.conf 側に書きます。
    ''
    + lib.concatMapStrings (p: ''
      # ${p.name}
      run-shell "${p.rtp}"
    '') tmuxPluginsToRun
    + lib.concatMapStrings (p: ''
      # ${p.name}
      source-file "${p.rtp}"
    '') tmuxPluginsToSource;
    ".config/opencode/plugins".source = mkDotfileSymlink "home/opencode/plugins";
    # ".config/zellij".source = mkDotfileSymlink "home/zellij";
    # Neovim
    ".config/nvim".source = mkDotfileSymlink "home/nvim";
    ".config/nvim_md".source = mkDotfileSymlink "home/nvim_md";
    ".config/nvim_ime".source = mkDotfileSymlink "home/nvim_ime";
    ".config/nvim_demo".source = mkDotfileSymlink "home/nvim_demo";
    ".config/nvim_minimum".source = mkDotfileSymlink "home/nvim_minimum";
    ".local/bin/nvim_md".source = mkDotfileSymlink "home/scripts/nvim_md.sh";
    ".local/bin/nvim_ime".source = mkDotfileSymlink "home/scripts/nvim_ime.sh";
    ".local/bin/nvim_demo".source = mkDotfileSymlink "home/scripts/nvim_demo.sh";
    ".local/bin/nvim_minimum".source = mkDotfileSymlink "home/scripts/nvim_minimum.sh";
    "${homeDirectory}/.dotfiles/home/nvim_ime/lua/util/operate_tmux.lua".source =
      mkDotfileSymlink "home/nvim/lua/util/operate_tmux.lua";
    # ZSH
    ".config/zsh".source = mkDotfileSymlink "home/zsh";
    ".config/sheldon/plugins.toml".source = mkDotfileSymlink "home/plugins.toml";
    # my script
    ".local/bin/flakes-update".source = mkDotfileSymlink "home/scripts/flakes-update.sh";
    ".local/bin/flakes-and-node2nix-update".source =
      mkDotfileSymlink "home/scripts/flakes-and-node2nix-update.sh";
    ".local/bin/notify".source = mkDotfileSymlink "home/scripts/notify.sh";
    ".local/bin/nbw".source = mkDotfileSymlink "home/scripts/wrap_nb.sh";
    ".local/bin/statusline-command".source = mkDotfileSymlink "home/scripts/statusline-command.sh";
    ".local/bin/claude_wrapper".source = mkDotfileSymlink "home/scripts/claude_wrapper.sh";
    ".local/bin/codex_wrapper".source = mkDotfileSymlink "home/scripts/codex_wrapper.sh";
    ".local/bin/pi_wrapper".source = mkDotfileSymlink "home/scripts/pi_wrapper.sh";
    ".local/bin/gemini_wrapper".source = mkDotfileSymlink "home/scripts/gemini_wrapper.sh";
    ".local/bin/open_prompt_pane".source = mkDotfileSymlink "home/scripts/open_prompt_pane.sh";
    ".local/bin/tmux_pane_resize".source = mkDotfileSymlink "home/scripts/tmux_pane_resize.sh";
    ".local/bin/get_winclipboard_image".source = mkDotfileSymlink "home/scripts/get_winclipboard_image.sh";
    ".local/bin/agent_state_daemon".source = mkDotfileSymlink "home/scripts/agent_state_daemon.js";
    ".local/bin/agent_picker".source = mkDotfileSymlink "home/scripts/agent_picker.sh";
    # tmux-which-key
    ".config/tmux/plugins/tmux-which-key/config.yaml".source =
      mkDotfileSymlink "home/tmux/tmux-which-key/config.yaml";
    ".local/share/tmux/plugins/tmux-which-key/init.tmux".source =
      mkDotfileSymlink "home/tmux/tmux-which-key/init.tmux";
  };

  # Home activation scripts
  home.activation = {
    prepareGithook = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      cp "${homeDirectory}/.dotfiles/home/git-pre-commit" \
         "${homeDirectory}/.dotfiles/.git/hooks/pre-commit"
    '';
    # 自作スクリプトに実行権限を付与する
    makeScriptsExecutable = lib.hm.dag.entryAfter [ "writeBoundary" ] ''
      chmod +x \
        "${homeDirectory}/.dotfiles/home/scripts/nvim_md.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/nvim_ime.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/nvim_demo.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/nvim_minimum.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/flakes-update.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/flakes-and-node2nix-update.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/notify.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/wrap_nb.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/statusline-command.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/claude_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/codex_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/pi_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/gemini_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/open_prompt_pane.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/tmux_pane_resize.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/get_winclipboard_image.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/agent_state_daemon.js" \
        "${homeDirectory}/.dotfiles/home/scripts/agent_picker.sh" \
        "${homeDirectory}/.dotfiles/home/tmux/tmux-which-key/init.tmux"
    '';
  };

  # ssh setting
  programs.ssh.matchBlocks = {
    "github.com" = {
      addKeysToAgent = "yes";
    };
  };

  # Nix が管理するパスを環境変数として渡す
  home.sessionVariables = {
    WSL_NOTIFY_SEND = "${wsl-notify-send}/bin/wsl-notify-send.exe";
  };

  # Import additional modules
  imports = [
    inputs.agent-skills-nix.homeManagerModules.default
    ./home/zsh/zsh.nix
    ./home/fzf.nix
    ./home/git.nix
    ./home/direnv.nix
    ./home/opencode/opencode.nix
  ];

  programs.agent-skills = {
    enable = true;
    sources = {
      local = {
        path = inputs.self + "/home/agent-skills";
      };
      security = {
        input = "claude-security-skills";
        subdir = "skills";
      };
    };
    skills.enableAll = true;
    targets = {
      claude = {
        dest = "${homeDirectory}/.claude/skills";
        structure = "symlink-tree";
      };
      codex = {
        dest = "${homeDirectory}/.codex/skills";
        structure = "copy-tree";
      };
    };
  };
}
