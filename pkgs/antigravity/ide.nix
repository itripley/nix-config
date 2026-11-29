# Antigravity IDE (VS Code-based), built like nixpkgs' antigravity-ide at the version in
# sources.json (./update.sh). Its agy extension runs antigravity-cli. See docs/MODULES.md.
{
  lib,
  buildVscode,
  fetchurl,
  writeShellScript,
  coreutils,
  antigravity-cli,
}:
let
  source = (lib.importJSON ./sources.json).ide;
  agy = lib.getExe antigravity-cli;
  extension = "resources/app/extensions/agy/vscode/extension.js";

  ide = buildVscode {
    inherit (source) version vscodeVersion;
    pname = "antigravity-ide";
    executableName = "antigravity-ide";
    longName = "Antigravity IDE";
    shortName = "Antigravity IDE";
    libraryName = "antigravity-ide";
    iconName = "antigravity-ide";
    commandLineArgs = "";

    src = fetchurl { inherit (source) url hash; };
    sourceRoot = "Antigravity IDE";

    tests = { };
    updateScript = ./update.sh;

    # The browser agent looks for Chrome at /opt/google/chrome/chrome: link Chromium there
    customizeFHSEnv =
      args:
      args
      // {
        extraBwrapArgs = (args.extraBwrapArgs or [ ]) ++ [ "--tmpfs /opt/google/chrome" ];
        extraBuildCommands = (args.extraBuildCommands or "") + ''
          mkdir -p "$out/opt/google/chrome"
        '';
        runScript = writeShellScript "antigravity-ide-wrapper" ''
          for candidate in google-chrome-stable google-chrome chromium-browser chromium; do
            if target=$(command -v "$candidate"); then
              ${coreutils}/bin/ln -sf "$target" /opt/google/chrome/chrome
              break
            fi
          done
          exec ${args.runScript} "$@"
        '';
      };

    meta = {
      description = "Google's agent-first IDE, based on VS Code";
      homepage = "https://antigravity.google/product/antigravity-ide";
      license = lib.licenses.unfree;
      sourceProvenance = with lib.sourceTypes; [ binaryNativeCode ];
      platforms = [ "x86_64-linux" ];
      mainProgram = "antigravity-ide";
    };
  };
in
# The agy extension would otherwise download its own agy into ~/.gemini/bin
ide.overrideAttrs (old: {
  postPatch = old.postPatch + ''
    sed -i -E \
      -e 's|this\.binaryAcquirer=[A-Za-z0-9_$]+;|this.binaryAcquirer=async()=>"${agy}";|' \
      -e 's|getInstalledTargetPath\(\)\{return [A-Za-z0-9_$]+\(\)\}|getInstalledTargetPath(){return "${agy}"}|' \
      ${extension}
    n=$(grep -oF '"${agy}"' ${extension} | wc -l)
    if [ "$n" != 2 ]; then
      echo "pkgs/antigravity/ide.nix: agy extension changed upstream ($n of 2 patches applied)" >&2
      exit 1
    fi
  '';
})
