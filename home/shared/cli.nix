# CLI tools on both machines (desktop-olivia and macbook-olivia)
{ pkgs, inputs, ... }:
{
  home.packages = with pkgs; [
    # Manages this repo's pins (.tack); from its own pin, prebuilt on cache.manic.systems
    inputs.tack.packages.${pkgs.stdenv.hostPlatform.system}.tack
    python3
    uv
    docker-compose
    tmux
    mc
    fastfetch
    jq
    gh
    btop
    # From Fedora
    go
    rustup # cargo/rustc; Fedora had cargo with ~/.cargo/bin on PATH
    lazydocker
  ];
}
