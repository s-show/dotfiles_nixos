{
  config,
  pkgs,
  lib,
  inputs,
  ...
}:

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

  # zeno.zsh と組み合わせて動作確認済みの Deno を使用する
  deno-2-8-3 = inputs.deno-nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.deno;

  # wsl-notify-send パッケージをインポート
  wsl-notify-send = import ./home/packages/wsl-notify-send.nix { inherit pkgs lib; };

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
      # deno-2-8-3
      nix-direnv
      age
      sops
      nodejs_24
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
      just
      lazygit
      statix
      deadnix
      dig
      openssl

      # Shell and terminal
      starship
      nb
      superfile
      sheldon
      herdr
      herdr-core

      # Programming languages and runtimes
      lua51Packages.luarocks-nix
      libgcc
      gnumake
      gcc

      # Language servers and formatters
      # 対応する Neovim 側の有効化一覧は home/nvim/lua/lsp/init.lua の servers。
      # 実行ファイル名（bin）とパッケージ名を揃えること。
      bash-language-server
      clang-tools # bin/clangd
      emmet-language-server
      lua-language-server
      nixd
      ruby-lsp
      typescript-language-server
      vim-language-server
      vscode-langservers-extracted # vscode-html/css/json/yaml-language-server
      gopls
      pylyzer
      # formatters
      kdlfmt # home/nvim/after/ftplugin/kdl.lua の formatprg
      nixfmt # nixd の settings.nixd.formatting.command
      selene
      stylua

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
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.codex
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.claude-code
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.pi
      inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.antigravity-cli
      # inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.opencode
      inputs.rtk-nixpkgs.legacyPackages.${pkgs.stdenv.hostPlatform.system}.rtk

      # Path to windows App
      (pkgs.writeShellScriptBin "clip.exe" ''
        /mnt/c/windows/System32/clip.exe "$@"
      '')
      (pkgs.writeShellScriptBin "explorer.exe" ''
        /mnt/c/windows/explorer.exe "$@"
      '')
    ];
  };

  # Dotfiles management
  home.file = {
    # App
    ".config/starship.toml".source = mkDotfileSymlink "home/starship.toml";
    ".config/superfile".source = mkDotfileSymlink "home/superfile";
    ".config/herdr/config.toml".source = mkDotfileSymlink "home/herdr/config.toml";
    ".config/opencode/plugins".source = mkDotfileSymlink "home/opencode/plugins";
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
    # ZSH
    ".config/zsh".source = mkDotfileSymlink "home/zsh";
    ".config/sheldon/plugins.toml".source = mkDotfileSymlink "home/plugins.toml";
    # my script
    ".local/bin/flakes-update".source = mkDotfileSymlink "home/scripts/flakes-update.sh";
    ".local/bin/notify".source = mkDotfileSymlink "home/scripts/notify.sh";
    ".local/bin/nbw".source = mkDotfileSymlink "home/scripts/wrap_nb.sh";
    ".local/bin/statusline-command".source = mkDotfileSymlink "home/scripts/statusline-command.sh";
    ".local/bin/claude_wrapper".source = mkDotfileSymlink "home/scripts/claude_wrapper.sh";
    ".local/bin/codex_wrapper".source = mkDotfileSymlink "home/scripts/codex_wrapper.sh";
    ".local/bin/pi_wrapper".source = mkDotfileSymlink "home/scripts/pi_wrapper.sh";
    ".local/bin/agy_wrapper".source = mkDotfileSymlink "home/scripts/agy_wrapper.sh";
    ".local/bin/get_winclipboard_image".source =
      mkDotfileSymlink "home/scripts/get_winclipboard_image.sh";
    ".local/bin/agent_state_daemon".source = mkDotfileSymlink "home/scripts/agent_state_daemon.js";
    ".local/bin/agent_picker".source = mkDotfileSymlink "home/scripts/agent_picker.sh";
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
        "${homeDirectory}/.dotfiles/home/scripts/notify.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/wrap_nb.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/statusline-command.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/claude_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/codex_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/pi_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/agy_wrapper.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/get_winclipboard_image.sh" \
        "${homeDirectory}/.dotfiles/home/scripts/agent_state_daemon.js" \
        "${homeDirectory}/.dotfiles/home/scripts/agent_picker.sh" \
    '';
  };

  # Nix が管理するパスを環境変数として渡す
  home.sessionVariables = {
    WSL_NOTIFY_SEND = "${wsl-notify-send}/bin/wsl-notify-send.exe";
  };

  # Import additional modules
  imports = [
    inputs.agent-skills-nix.homeManagerModules.default
    ./home/zsh/zsh.nix
    ./home/fish/fish.nix
    ./home/fzf.nix
    ./home/git.nix
    ./home/direnv.nix
    ./home/zoxide/zoxide.nix
  ];

  programs = {
    # Enable Home Manager
    home-manager.enable = true;
    # ssh setting
    ssh.matchBlocks = {
      "github.com" = {
        addKeysToAgent = "yes";
      };
    };
    agent-skills = {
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
  };
}
