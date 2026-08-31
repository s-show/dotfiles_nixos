{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    # zeno.zsh が Deno 2.9.5 で segmentation fault を起こすため、動作確認済みの 2.8.3 を固定
    deno-nixpkgs.url = "github:NixOS/nixpkgs/f76e4c7b1840704deda511ab34f37b829f6b5636";
    rtk-nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
    home-manager.url = "github:nix-community/home-manager/";
    home-manager.inputs.nixpkgs.follows = "nixpkgs";
    sops-nix.url = "github:Mic92/sops-nix";
    sops-nix.inputs.nixpkgs.follows = "nixpkgs";
    neovim-nightly-overlay.url = "github:nix-community/neovim-nightly-overlay";
    llm-agents.url = "github:numtide/llm-agents.nix";
    agent-skills-nix.url = "github:Kyure-A/agent-skills-nix";
    agent-skills-nix.inputs.nixpkgs.follows = "nixpkgs";
    agent-skills-nix.inputs.home-manager.follows = "home-manager";
    nixos-wsl.url = "github:nix-community/NixOS-WSL";
    nixos-wsl.inputs.nixpkgs.follows = "nixpkgs";
    claude-security-skills.url = "github:sabakan0123/claude-security-skills";
    claude-security-skills.flake = false;

    # graphify (https://github.com/Graphify-Labs/graphify) のパッケージング用
    pyproject-nix.url = "github:pyproject-nix/pyproject.nix";
    pyproject-nix.inputs.nixpkgs.follows = "nixpkgs";
    uv2nix.url = "github:pyproject-nix/uv2nix";
    uv2nix.inputs.pyproject-nix.follows = "pyproject-nix";
    uv2nix.inputs.nixpkgs.follows = "nixpkgs";
    pyproject-build-systems.url = "github:pyproject-nix/build-system-pkgs";
    pyproject-build-systems.inputs.pyproject-nix.follows = "pyproject-nix";
    pyproject-build-systems.inputs.uv2nix.follows = "uv2nix";
    pyproject-build-systems.inputs.nixpkgs.follows = "nixpkgs";
    graphify-src.url = "github:Graphify-Labs/graphify";
    graphify-src.flake = false;
  };

  outputs =
    inputs:
    let
      # 各マシンのシステムタイプを定義する辞書
      systems = {
        desktop = "x86_64-linux";
        zenbook = "aarch64-linux";
      };

      lib = inputs.nixpkgs.lib;
      forAllSystems = lib.genAttrs (builtins.attrValues systems);

      # graphify (https://github.com/Graphify-Labs/graphify) を uv2nix でソースからビルドする
      graphifyWorkspace = inputs.uv2nix.lib.workspace.loadWorkspace {
        workspaceRoot = inputs.graphify-src;
      };

      graphifyOverlay = graphifyWorkspace.mkPyprojectOverlay { sourcePreference = "wheel"; };

      # wheel が無くソースビルドになるパッケージ（tree-sitter 系の C 拡張）に C コンパイラを補ってやる
      graphifyOverrides =
        pkgs: final: prev:
        lib.mapAttrs (
          name: drv:
          drv.overrideAttrs (old: {
            nativeBuildInputs = (old.nativeBuildInputs or [ ]) ++ [ pkgs.stdenv.cc ];
          })
        ) (lib.filterAttrs (name: _: lib.hasPrefix "tree-sitter-" name) prev);

      graphifyPythonSets = forAllSystems (
        system:
        let
          pkgs = inputs.nixpkgs.legacyPackages.${system};
          python = pkgs.python3;
        in
        (pkgs.callPackage inputs.pyproject-nix.build.packages { inherit python; }).overrideScope (
          lib.composeManyExtensions [
            inputs.pyproject-build-systems.overlays.wheel
            graphifyOverlay
            (graphifyOverrides pkgs)
          ]
        )
      );

      graphifyPackages = forAllSystems (
        system: graphifyPythonSets.${system}.mkVirtualEnv "graphify-env" graphifyWorkspace.deps.default
      );

      # notonoto のビルド修正
      # NOTONOTO の fonttools_script.py は「pyftmerge が cmap format 14（異体字シーケンス）を
      # 落とす」前提で、マージ前の日本語フォントから取り出した cmap_format_14 を無条件に append する。
      # しかし fontTools 4.58.1 で pyftmerge が format 14 のマージに対応したため、マージ済み
      # フォントにも format 14 が残るようになり、TTX に cmap_format_14 が2個並ぶ。
      # さらに fontTools 4.62.0 で cmap サブテーブルの (platformID, platEncID, language) 重複が
      # コンパイル時エラーになったため、(0, 5, 255) の重複でビルドが失敗する。
      # append の前に既存の cmap_format_14 を取り除き、fontTools 4.58.1 以前と同じ結果に戻す。
      notonotoOverlay = final: prev: {
        notonoto = prev.notonoto.overrideAttrs (old: {
          postPatch = (old.postPatch or "") + ''
            substituteInPlace fonttools_script.py \
              --replace-fail \
                'target_cmap.append(source_cmap_format_14)' \
                'target_cmap[:] = [e for e in target_cmap if e.tag != "cmap_format_14"]; target_cmap.append(source_cmap_format_14)'
          '';
        });
      };

      # NixOS のシステム構成を作成するヘルパー関数（Home Manager統合版）
      mkNixosSystem =
        machine: system:
        inputs.nixpkgs.lib.nixosSystem {
          system = system;
          modules = [
            ./configuration.nix
            inputs.nixos-wsl.nixosModules.default
            inputs.sops-nix.nixosModules.sops
            # Home ManagerをNixOSモジュールとして統合
            inputs.home-manager.nixosModules.home-manager
            {
              # nixpkgsにoverlayを適用
              nixpkgs.overlays = [
                inputs.neovim-nightly-overlay.overlays.default
                notonotoOverlay
              ];
              # Home Manager設定
              home-manager.useGlobalPkgs = true;
              home-manager.useUserPackages = true;
              home-manager.users.s-show = import ./home.nix;
              home-manager.extraSpecialArgs = { inherit inputs; };
            }
          ];
        };
    in
    {
      nixosConfigurations = builtins.listToAttrs (
        map (machine: {
          name = machine;
          value = mkNixosSystem machine (systems.${machine});
        }) (builtins.attrNames systems)
      );

      packages = forAllSystems (system: {
        graphify = graphifyPackages.${system};
      });
    };
  nixConfig = {
    extra-substituters = [ "https://cache.numtide.com" ];
    extra-trusted-public-keys = [ "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g=" ];
  };
}
