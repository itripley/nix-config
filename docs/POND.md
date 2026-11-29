# How Pond came to NixOS

The story of the second desktop, from "set niri up like Butterfly's Pond distro" to what runs now:
niri with Pond's look, adapted to NixOS. It's told in order, with the reasons; the settings
themselves are in [MODULES.md](MODULES.md) and the decisions in [DESIGN.md](DESIGN.md) §13. What was
tested at each step is in [VERIFICATION.md](VERIFICATION.md).

## Where it started

Pond is Butterfly's Linux distro. Its desktop is niri, and its packages are PKGBUILDs
([bflycomputer/pond-pkgbuilds](https://github.com/bflycomputer/pond-pkgbuilds)). Olivia wanted
that desktop next to Plasma, set up exactly as Pond has it, without Plasma changing.

The first finding: Pond's niri config is only a thin layer. Nearly everything you see (wallpaper
and daylight sky, sidebar, notifications, lock screen, settings, the volume and brightness keys)
is Pond's Quickshell shell, in
[bflycomputer/pond-interface](https://github.com/bflycomputer/pond-interface) (BSD-3-Clause), next
to the niri and kitty config. So "Pond's niri config" meant packaging the whole interface.

## 1. Packaging pond-interface (2026-11-23)

`pkgs/pond-interface/package.nix`, at upstream commit `7825829`:

- **Built from unstable.** The shell's native plugin asks for Qt 6.12 and stable has 6.11. The
  plugins must match the Qt Quickshell runs on, so this one package comes from `pkgs.unstable`.
- **The `/usr` paths of a distro install** (`/usr/share/pond-interface`, `/usr/bin/qs`, `nmcli`,
  xkb rules, `zone.tab`, …) point into the store or at plain names on PATH. The build fails if an
  update brings a new `/usr/` path, so none slips through.
- **`bin/qs`** is Quickshell wrapped with Pond's QML modules and everything the shell runs (Python
  with PyGObject and PyQt6, nmcli, pactl, brightnessctl, ddcutil, …).
- **Fonts and launcher.** Onest and Advent Pro come from the commit Pond's own package uses.
  Pond's title font isn't public, so ABC Gramercy (a licensed trial zip, gitignored) stands in for
  it. Pond's launcher is Butterfly's Vicinae fork, pinned (now a tack pin, `pond-launcher`) at the
  commit Pond ships.

Checked before any switch: `niri validate` on Pond's config, and the shell and lock screen rendered
in a headless sway with no errors except for what the sandbox lacked.

## 2. A separate user first (2026-11-23)

The first version ran Pond as a new user, `ripley`, with niri from NixOS's own module
(`modules/nixos/niri.nix`). A separate account isolates completely: olivia's home-manager
generation stayed byte-identical, and the system diff only added things.

That isolation turned out to be the problem. After the first login Olivia wanted the same apps,
logins and files as in Plasma, and two accounts can't share those (file ownership, browser profile
locks, a KWallet encrypted per user). The first login also showed niri only on the Sun.

## 3. Into olivia's account (2026-11-23)

Pond moved into olivia's home (`home/pond`), and the isolation moved from "another user" into how
it's wired:

- **Everything Pond starts hangs off `niri.service`**, so none of it runs in Plasma. Plasma's own
  things that would clash are turned off under niri (plasma-manager's login script, upstream
  Vicinae's service).
- **Hidden from Plasma.** kitty, Nautilus and `qs` are installed as bare binaries with
  `OnlyShowIn=niri` entries, so they don't land in Plasma's menu or default apps. Pond's launcher
  keeps its data in its own `pond-launcher` folders, not Vicinae's.
- **Pond's two layers kept as Pond lays them out.** The "shell" layer of the niri config is
  read-only in the store and follows updates. The personal `cfg/*.kdl` files are copied once and
  never overwritten, because Pond's settings app edits them.
- **Logins.** Chromium and Electron decide where to keep logins from the desktop's name: only
  `KDE` with session version 6 means KWallet. So apps started under niri see `niri:KDE`, and
  `pond-kwallet.service` unlocks the wallet at login as Plasma does. GNOME Keyring, which the niri
  module turns on, stays off so it can't compete with KWallet in Plasma either.
- **Monitors.** `display.kdl` sets the Dell at 165 Hz with the focus, the Sun at 75 Hz on its
  right, and turns HDMI-A-2 off (it reported a phantom 640×480 screen). After this the Dell worked.
  Which change fixed it isn't known, because several went in together.

The cost: one desktop at a time. Plasma and niri share `graphical-session.target`, so log out of one
before using the other.

## 4. What the first evenings turned up (2026-11-23)

Each was diagnosed from the journal and fixed without touching how Plasma works on its own:

- **A crash notification after leaving Plasma for niri.** PipeWire's X11 bell module crashed at
  logout, and DrKonqi then reported a cascade of aborts. DrKonqi now only runs with a display, and
  the bell module is off.
- **Light edges in Firefox's sidebar under niri.** The settings portal had restarted during
  Plasma's logout and stayed Plasma's. `portal-check` restarts it when it belongs to the other
  desktop.
- **No drives or trash in Files.** Nautilus needs GVfs, which Plasma doesn't use, so it's wired in
  for Nautilus alone. The Windows disk and Unraid shares are sidebar bookmarks.
- **kitty with WezTerm's backgrounds**, each tab with its own image, plus Pond's blur.

## 5. Olivia's settings as the defaults (2026-11-24)

Scaling, the scroll binds (Super + scroll through windows, as Olivia uses them) and mouse speed were
made the starting values of a new install. They're patches to Pond's files, not copies, so Pond's
updates still come through, and the build fails if a patched line moves.

## 6. Pond's look, not its identity (2026-11-24)

This is NixOS, not Pond, so whatever presented itself as Pond or only worked with Pond's package
manager was replaced, and the look, themes and keys stayed. Olivia chose this over forking the shell
or switching to another one. It lives in `pkgs/pond-interface/nixos/`, on top of upstream:

- **`nixos.patch`:**
  - The update badge used to run Pond's package manager and failed at every login. Now it says
    "Restart recommended" when the booted kernel isn't the system's.
  - The timezone is read-only, since NixOS sets it.
  - The tutorial scrolls the way Olivia's binds do.
- **`Footer.qml` and `niri.svg`:** the Information page shows NixOS and niri, with links to NixOS's
  packages, options and wiki, and to this repo.
- **`manual/`:** Olivia's own manual (`home/olivia/dotfiles/niri/manual.md`), live, with the keys
  read from niri's config each time it opens, so they can't go stale.
- **A branding check:** Pond's and Butterfly's art is removed, and the build fails if an update
  brings a Butterfly link back.
- **Not renamed:** the internal `pond-*` names. They don't show, the saved settings live under them,
  and renaming would conflict with every update.
- **Licensing:** `Footer.qml` and the patch are Butterfly's code with changes, so Butterfly's
  BSD-3 license sits next to them.

Switched the same day. Olivia likes it.

## How it was tested

Nothing was tried on the real desktop first. The shell, lock screen and launcher ran in a headless
sway inside `bwrap`, with a scratch `$HOME`, runtime, cache and state directories, and a private
D-Bus session bus without service directories. Two lessons from that sandbox:
- A bus *with* service directories started olivia's ksecretd in the sandbox, which crashed for
  lack of a display, and DrKonqi showed it on the real desktop.
- Without scratch cache and state directories, the test windows overwrote kitty's and Konsole's
  saved window sizes.

Before each switch, `niri validate` ran on the assembled config, `nvd diff` showed what changed,
and olivia's Plasma files were compared to show that only Pond's own entries differed.

## Keeping it up to date

- **pond-interface:** bump `rev`, `version` and `hash` in `pkgs/pond-interface/package.nix`, build,
  fix what `nixos.patch` or the branding check stops at, `niri validate` the new config, then look
  at the Information page and the manual (MODULES, `pkgs/pond-interface`).
- **The launcher:** a new commit in its `?rev=` in `.tack/pins.toml`, then `tack update
  pond-launcher`. Use the commit Pond's own package moves to.
- **niri** comes from stable nixpkgs and moves with it.
- **The manual:** edit `home/olivia/dotfiles/niri/manual.md`; no rebuild needed.

## Where it all is

| Part | File | Reference |
|---|---|---|
| niri itself, portals, GVfs, keyring off | `modules/nixos/niri.nix` | MODULES |
| Pond in olivia's account | `home/pond/default.nix`, `display.kdl`, `fonts.nix` | MODULES |
| The packaged interface | `pkgs/pond-interface/package.nix` | MODULES |
| NixOS instead of Pond | `pkgs/pond-interface/nixos/` | MODULES, DESIGN §13 |
| The manual | `home/olivia/dotfiles/niri/manual.md` | in niri: Settings > Information > Manual |
| kitty | `home/olivia/dotfiles/kitty/` | MODULES (`home/pond`) |
| The launcher pin | `.tack/pins.toml` (`pond-launcher`) | DESIGN §4 |
| What was tested | | VERIFICATION: "niri + Pond desktop", "niri + Pond in olivia's account", "Crash notification after leaving Plasma", "Portal from the other desktop", "Drives in Files", "niri without Pond" |
| Hand checks still open | | VERIFICATION, "Still to check by hand" |
