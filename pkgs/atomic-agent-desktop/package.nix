# Atomic Agent's desktop app (Electron), from upstream's AppImage. It runs its own bundled agent
# and llama.cpp. Data stays in ~/.atomic-agent and ~/.config/Atomic Agent. See docs/MODULES.md.
{
  lib,
  appimageTools,
  fetchurl,
}:
let
  pname = "atomic-agent-desktop";
  version = "0.0.11";

  src = fetchurl {
    url = "https://github.com/AtomicBot-ai/atomic-agent/releases/download/desktop-v${version}/Atomic-Agent-${version}-x86_64.AppImage";
    hash = "sha256-Vm3uOPWPgVtP5FLgGo50Fv98xggbrM5DgVKy9vSfv7A=";
  };

  contents = appimageTools.extractType2 { inherit pname version src; };
in
appimageTools.wrapType2 {
  inherit pname version src;

  extraInstallCommands = ''
    install -Dm444 ${contents}/atomic-agent-desktop.desktop -t $out/share/applications
    substituteInPlace $out/share/applications/atomic-agent-desktop.desktop \
      --replace-fail 'Exec=AppRun' 'Exec=atomic-agent-desktop'
    cp -r ${contents}/usr/share/icons $out/share
  '';

  meta = {
    description = "Desktop app for Atomic Agent, a local-first AI agent";
    homepage = "https://github.com/AtomicBot-ai/atomic-agent";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "atomic-agent-desktop";
  };
}
