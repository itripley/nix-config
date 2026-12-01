# What every NixOS machine gets (PCs and WSL): the user, Nix settings, nh, nix-ld
{ config, pkgs, ... }:
{
  users.users.olivia = {
    isNormalUser = true;
    uid = 1000; # fixed, so files on the SMB/NTFS mounts (storage.nix) keep their owner
    description = "Olivia";
    shell = pkgs.fish;
    extraGroups = [
      "wheel"
      "networkmanager"
      "audio"
      "video"
      "docker"
      "gamemode"
      "i2c"
    ];
  };
  programs.fish.enable = true;

  nix.settings = {
    experimental-features = [
      "nix-command"
      "flakes"
    ];
    auto-optimise-store = true;
    # Prebuilt Vicinae, tack and llm-agents from their pins (.tack/pins.toml). Set here, system-wide,
    # because flake nixConfig would need a trusted user.
    extra-substituters = [
      "https://vicinae.cachix.org"
      "https://cache.manic.systems"
      "https://cache.numtide.com"
    ];
    extra-trusted-public-keys = [
      "vicinae.cachix.org-1:1kDrfienkGHPYbkpNj1mWTr7Fm1+zcenzgTizIcI3oc="
      "cache.manic.systems-1:s6OZanN8Us8vRi0jVivP3qlMn0cYHBjBALKrNe5nH8s="
      "niks3.numtide.com-1:DTx8wZduET09hRmMtKdQDxNNthLQETkc/yaX7M4qK0g="
    ];
    # trusted-users stays at the default (root only). Don't add @wheel: a trusted user can set
    # substituters/build hooks, i.e. become root without sudo's password. nh goes through sudo.
  };
  # No legacy channels: <nixpkgs> and `nix shell nixpkgs#…` resolve to this flake's nixpkgs
  # (nix.registry / nix.nixPath are pinned by nixosSystem).
  nix.channel.enable = false;

  # `nh os switch` / `nh os boot` — nicer nixos-rebuild, plus automatic GC
  programs.nh = {
    enable = true;
    # The checkout. home-manager's live dotfile links point here too (~/nix-config)
    flake = "${config.users.users.olivia.home}/nix-config";
    clean = {
      enable = true;
      extraArgs = "--keep 10 --keep-since 14d";
    };
  };

  # Lets unpatched binaries run (Mason LSPs in LazyVim, VS Code server, downloaded tools)
  programs.nix-ld.enable = true;

  # git and an editor come from home-manager for olivia (gitFull, neovim with vim/vi aliases);
  # root has nano. Nix fetches flakes without a git binary.
  environment.systemPackages = with pkgs; [
    wget
    curl
    pciutils
    usbutils
  ];
}
