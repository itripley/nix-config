# Atomic Agent CLI (`atomic-agent`, alias `atag`): upstream's prebuilt Node single-executable
# bundle, patched for NixOS. Data stays in ~/.atomic-agent. See docs/MODULES.md.
{
  lib,
  stdenv,
  fetchurl,
  autoPatchelfHook,
  makeWrapper,
  chromium,
  versionCheckHook,
}:
stdenv.mkDerivation (finalAttrs: {
  pname = "atomic-agent";
  version = "0.10.0";

  src = fetchurl {
    url = "https://github.com/AtomicBot-ai/atomic-agent/releases/download/v${finalAttrs.version}/atomic-agent-linux-x64.tar.gz";
    hash = "sha256-IuAJX8+Lg58z9SD3c+25U5asBlLcCzAsALd865PCpoo=";
  };

  sourceRoot = "linux-x64";

  nativeBuildInputs = [
    autoPatchelfHook
    makeWrapper
  ];
  buildInputs = [ stdenv.cc.cc.lib ]; # libstdc++, libgcc_s, libatomic

  # The app is appended to the node binary; stripping would cut it off
  dontStrip = true;

  installPhase = ''
    runHook preInstall

    # musl build of the keyring module (the glibc one is used)
    rm -r node_modules/@napi-rs/keyring-linux-x64-musl

    # grammars/, node_modules/, starter-skills/, vendor/rg are looked up next to the binary
    mkdir -p $out/lib/atomic-agent $out/bin
    cp -r atomic-agent assets grammars node_modules starter-skills vendor $out/lib/atomic-agent/

    makeWrapper $out/lib/atomic-agent/atomic-agent $out/bin/atomic-agent \
      --set-default ATOMIC_AGENT_UPDATE_CHECK_ON_STARTUP 0 \
      --set-default ATOMIC_AGENT_BROWSER_EXECUTABLE_PATH ${lib.getExe chromium}
    ln -s atomic-agent $out/bin/atag

    runHook postInstall
  '';

  nativeInstallCheckInputs = [ versionCheckHook ];
  doInstallCheck = true;

  meta = {
    description = "Local-first AI agent that runs open-weight models through llama.cpp";
    homepage = "https://github.com/AtomicBot-ai/atomic-agent";
    license = lib.licenses.mit;
    sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
    platforms = [ "x86_64-linux" ];
    mainProgram = "atomic-agent";
  };
})
