# Antigravity CLI (`agy`): Google's binary at the version in sources.json (./update.sh).
# See docs/MODULES.md.
{
  lib,
  stdenvNoCC,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  versionCheckHook,
}:
let
  source = (lib.importJSON ./sources.json).cli;
in
stdenvNoCC.mkDerivation {
  pname = "antigravity-cli";
  inherit (source) version;

  src = fetchurl { inherit (source) url hash; };
  sourceRoot = ".";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];

  dontConfigure = true;
  dontBuild = true;

  installPhase = ''
    runHook preInstall

    install -Dm755 antigravity $out/lib/antigravity-cli/agy
    # Its updater replaces its own binary, which can't work in the store
    makeWrapper $out/lib/antigravity-cli/agy $out/bin/agy \
      --set AGY_CLI_DISABLE_AUTO_UPDATE true

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Google's terminal agent for Antigravity";
    homepage = "https://antigravity.google";
    license = lib.licenses.unfree;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "agy";
  };
}
