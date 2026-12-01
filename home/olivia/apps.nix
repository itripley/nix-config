# Windows → Linux app mapping. See docs/MIGRATION.md for the full table.
{ pkgs, inputs, ... }:
{
  home.packages = with pkgs; [
    # Browsers: Firefox in firefox.nix, Chromium below (programs.chromium)

    # From the old Fedora install (btop, pokemon-colorscripts: home/shared/)
    high-tide # TIDAL client (was a Flatpak)

    # Chat & social
    # Serein, native Discord client (flake input).
    # postPatch lowers the hard-coded 600x520 minimum window size.
    (inputs.serein.packages.${pkgs.stdenv.hostPlatform.system}.default.overrideAttrs (old: {
      postPatch = (old.postPatch or "") + ''
        substituteInPlace apps/desktop/src/app_settings.rs \
          --replace-fail 'MIN_WINDOW_SIZE: [u32; 2] = [600, 520];' \
                         'MIN_WINDOW_SIZE: [u32; 2] = [400, 300];'
      '';
    }))
    legcord

    # Productivity
    bitwarden-desktop
    # Obsidian: obsidian.nix (programs.obsidian, with the vault's plugins)
    sublime4
    termius

    # Creative: image / video / 3D
    pkgsRocm.blender # HIP render on the 7800 XT
    davinci-resolve # Premiere / Avid
    # OBS: programs.obs-studio below

    # Audio / music production
    qpwgraph # PipeWire patchbay (Voicemeeter routing)

    # Playback & media
    # mpv (MPC-BE + madVR + LAV): mpv.nix
    mpc-qt
    # Launcher renamed to the window's Wayland app ID (tv.plex.Plex) so the task manager groups
    # the window with it. Check again on the next Plex update (the assert says so).
    (
      assert lib.assertMsg (lib.versionOlder plex-desktop.version "1.113.0")
        "home/olivia/apps.nix: plex-desktop is ${plex-desktop.version}; check whether its launcher still needs renaming to tv.plex.Plex.desktop";
      symlinkJoin {
        name = "plex-desktop-${plex-desktop.version}";
        paths = [ plex-desktop ];
        postBuild = ''
          rm $out/share/applications/plex-desktop.desktop
          cp ${plex-desktop}/share/applications/plex-desktop.desktop \
            $out/share/applications/tv.plex.Plex.desktop
        '';
      }
    )
    # plex-mpv-shim: mpv.nix
    # Under niri, Plexamp renders at DPR 1 and niri upscales it to the 1.25 output scale (blurry,
    # worst in the visualizer); force niri's scale (home/pond/display.kdl). Plasma unchanged.
    (symlinkJoin {
      name = "plexamp-${plexamp.version}";
      paths = [ plexamp ];
      nativeBuildInputs = [ makeWrapper ];
      postBuild = ''
        rm $out/bin/plexamp
        makeWrapper ${plexamp}/bin/plexamp $out/bin/plexamp \
          --run 'case "''${XDG_CURRENT_DESKTOP-}" in *niri*) set -- --force-device-scale-factor=1.25 "$@" ;; esac'
      '';
    })
    # Launched with --no-sandbox: before 9.0 its zygotes crash and the window stays blank.
    # Drop the wrapper once nixpkgs has 9.0 (the assert says so).
    (
      assert lib.assertMsg (lib.versionOlder tidal-hifi.version "9.0.0")
        "home/olivia/apps.nix: tidal-hifi is ${tidal-hifi.version}; drop the --no-sandbox wrapper";
      symlinkJoin {
        name = "tidal-hifi-${tidal-hifi.version}";
        paths = [ tidal-hifi ];
        nativeBuildInputs = [ makeWrapper ];
        postBuild = "wrapProgram $out/bin/tidal-hifi --add-flags --no-sandbox";
      }
    )
    pear-desktop
    ffmpeg-full
    yt-dlp
    qbittorrent

    # Comics
    yacreader # cbz/cbr/cb7 reader + library
    unar # RAR extractor Okular needs for .cbr

    # Games
    # Java 21 (Minecraft 1.20.5+) and 25 only; the default also bundles 8 and 17 (~0.7 GiB) for
    # 1.16 and older. Add jdk17 / jdk8 back here for those versions.
    (prismlauncher.override {
      jdks = [
        jdk25
        jdk21
      ];
    })
    heroic # Epic / GOG / Amazon
    lutris # Ubisoft / EA
    protonplus

    # Windows-utility replacements
    fsearch # Everything
    flameshot # ShareX (Spectacle is built in too)
    localsend
    croc
    _7zz
    # NetBird tray app comes from services.netbird (networking.nix), wrapped for its socket

    # AI
    unstable.claude-code
    # Claude Desktop (flake input): Anthropic's .deb, run with --no-sandbox (no setuid in the store)
    inputs.claude-desktop.packages.${pkgs.stdenv.hostPlatform.system}.default
    antigravity-cli # agy (pkgs/antigravity, updated with its update.sh)
    antigravity-ide.fhs
    atomic-agent # CLI, also as `atag` (pkgs/atomic-agent)
    atomic-agent-desktop # its desktop app (pkgs/atomic-agent-desktop)
    inputs.llm-agents.packages.${pkgs.stdenv.hostPlatform.system}.omp # oh-my-pi
  ];

  # Extensions Helium had on Windows; Chromium fetches them from the Web Store
  programs.chromium = {
    enable = true;
    extensions = [
      { id = "nngceckbapebfimnlniiiahkandclblb"; } # Bitwarden
      { id = "fcoeoabgfenejglbffodgkkbkcdhcgfn"; } # Claude
    ];
  };

  # Image Reaction, the third Windows plugin, isn't in nixpkgs
  programs.obs-studio = {
    enable = true;
    plugins = with pkgs.obs-studio-plugins; [
      obs-backgroundremoval
      obs-scale-to-sound
    ];
  };
}
