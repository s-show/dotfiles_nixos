# Edit this configuration file to define what should be installed on
# your system. Help is available in the configuration.nix(5) man page, on
# https://search.nixos.org/options and in the NixOS manual (`nixos-help`).

# NixOS-WSL specific options are documented on the NixOS-WSL repository:
# https://github.com/nix-community/NixOS-WSL

{
  config,
  lib,
  pkgs,
  inputs,
  ...
}:
let
  hostname =
    if pkgs.stdenv.hostPlatform.system == "x86_64-linux" then
      "desktop"
    else if pkgs.stdenv.hostPlatform.system == "aarch64-linux" then
      "zenbook"
    else
      "generic";
in
{
  networking.hostName = hostname;

  imports = [
    # NixOS-WSL modules are imported via flake input in flake.nix
  ];

  sops = {
    defaultSopsFile = ./secrets/secrets.yaml;
    defaultSopsFormat = "yaml";
    age.keyFile = "/home/s-show/.config/sops/age/keys.txt";
    secrets = {
      OPENROUTER_API_KEY = {
        owner = config.users.users.s-show.name;
      };
      OPENAI_API_KEY = {
        owner = config.users.users.s-show.name;
      };
      CEREBRAS_API_KEY = {
        owner = config.users.users.s-show.name;
      };
      GEMINI_API_KEY = {
        owner = config.users.users.s-show.name;
      };
      BRAVE_SEARCH_API_KEY = {
        owner = config.users.users.s-show.name;
      };
      GITHUB_MCP_PAT = {
        owner = config.users.users.s-show.name;
      };
      EXA_API_KEY = {
        owner = config.users.users.s-show.name;
      };
    };
  };

  # SOPS は `$XDG_CONFIG_HOME/sops/age/keys.txt` → `$HOME/.config/sops/age/keys.txt` の順番で
  # 鍵ペアを探すので、鍵ペアの保存場所を別にしている。
  # これにより、鍵ペアを GitHub にアップロードする危険性も減少する。

  # WSL specific settings
  wsl = {
    enable = true;
    defaultUser = "s-show";
    interop.includePath = false;
    interop.register = true;
    wslConf.interop.appendWindowsPath = false;
  };

  # Disable boot loader and file system checks for WSL
  boot.loader.grub.enable = false;
  fileSystems."/" = {
    device = "none";
    fsType = "tmpfs";
  };

  virtualisation.docker.enable = true;

  nix = {
    settings = {
      experimental-features = [
        "nix-command"
        "flakes"
      ];
    };
  };
  nixpkgs.config.allowUnfree = true;
  users.users.s-show = {
    isNormalUser = true;
    uid = 1001;
    extraGroups = [
      "wheel"
      "docker"
    ];
    shell = pkgs.fish;
    openssh.authorizedKeys.keys = [
      "ssh-ed25519 AAAAC3NzaC1lZDI1NTE5AAAAIDgYqMPdq2cMlRxosY1R8af5rU4sQoU5Gcs0Oj5mRN5u"
    ];
  };

  programs = {
    nix-ld = {
      enable = true;
    };
    git = {
      enable = true;
    };
    vim = {
      enable = true;
    };
    zsh = {
      enable = true;
    };
    fish = {
      enable = true;
    };
    starship = {
      enable = true;
    };
    ssh = {
      startAgent = true;
    };
  };

  services.openssh = {
    enable = true;
    ports = [ 22 ];
    settings = {
      UseDns = true;
      PasswordAuthentication = false;
      KbdInteractiveAuthentication = false;
    };
  };

  security.sudo = {
    enable = true;
  };

  environment.systemPackages = with pkgs; [
    vim
    git
  ];
  environment.localBinInPath = true;

  # This value determines the NixOS release from which the default
  # settings for stateful data, like file locations and database versions
  # on your system were taken. It's perfectly fine and recommended to leave
  # this value at the release version of the first install of this system.
  # Before changing this value read the documentation for this option
  # (e.g. man configuration.nix or on https://nixos.org/nixos/options.html).
  system.stateVersion = "24.11"; # Did you read the comment?

  #services.openssh.enable = true;

  # Timezone
  time.timeZone = "Asia/Tokyo";
}
