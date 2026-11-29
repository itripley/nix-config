{
  description = "NixOS, nix-darwin, NixOS-WSL and standalone home-manager configs for Olivia's machines";

  # No flake inputs: they're tack pins, declared in .tack/pins.toml and locked in
  # .tack/pins.lock.json. `tack look -v <pin>` / `tack update <pin>` replace `nix flake update`.
  outputs =
    { self, ... }:
    let
      # Every pin, as flake inputs would be (plus self), for the modules' `inputs` argument
      inputs = import ./.tack // {
        inherit self;
      };
      inherit (inputs)
        nixpkgs
        nixpkgs-unstable
        nixpkgs-darwin
        nix-darwin
        home-manager
        plasma-manager
        disko
        nix-flatpak
        ;
      inherit (nixpkgs) lib;

      # Workarounds for packages that don't build in the pinned nixpkgs
      buildFixes = import ./overlays/build-fixes.nix;
      # Packages defined in this repo (pkgs/)
      localPackages = import ./overlays/packages.nix;

      # One nixpkgs config for both package sets (stable and pkgs.unstable)
      nixpkgsConfig = {
        allowUnfree = true;
        # Only needed by Sublime Text 4 (still links the EOL OpenSSL 1.1).
        # Remove together with sublime4 in home/olivia/apps.nix.
        permittedInsecurePackages = [ "openssl-1.1.1w" ];
      };

      # Fast-moving tools (AI CLIs etc.) come from unstable as pkgs.unstable.<name>
      unstableOverlay = _final: prev: {
        unstable = import nixpkgs-unstable {
          inherit (prev.stdenv.hostPlatform) system;
          config = nixpkgsConfig;
          overlays = [ buildFixes ];
        };
      };

      # Same overlays and config on both hosts
      nixpkgsModule = {
        nixpkgs.overlays = [
          buildFixes
          localPackages
          unstableOverlay
        ];
        nixpkgs.config = nixpkgsConfig;
      };

      # home-manager settings both hosts use (the NixOS and nix-darwin modules take the same ones)
      homeManagerModule = {
        home-manager = {
          useGlobalPkgs = true;
          useUserPackages = true;
          backupFileExtension = "hm-backup";
          extraSpecialArgs = { inherit inputs; };
        };
      };

      # Tooling for working on this repo (formatter, lint, dev shell) on both hosts; stable is enough
      system = "x86_64-linux";
      toolingNixpkgs = {
        x86_64-linux = nixpkgs;
        aarch64-darwin = nixpkgs-darwin;
      };
      forEachSystem = f: lib.mapAttrs (sys: np: f np.legacyPackages.${sys}) toolingNixpkgs;
      # Generated files, left as written: hardware-configuration.nix (nixos-generate-config) and
      # tack's resolver (tack init / tack update rewrite it)
      generated = [
        "hosts/*/hardware-configuration.nix"
        ".tack/default.nix"
      ];

      # Every directory in hosts/ is a machine (scripts/bootstrap.sh adds new ones):
      # darwin-configuration.nix makes it a Mac, configuration.nix a NixOS system
      hostNames = lib.attrNames (
        lib.filterAttrs (_: type: type == "directory") (builtins.readDir ./hosts)
      );
      isMac = name: builtins.pathExists ./hosts/${name}/darwin-configuration.nix;

      mkNixos =
        name:
        lib.nixosSystem {
          specialArgs = { inherit inputs; };
          modules = [
            nixpkgsModule
            disko.nixosModules.disko
            inputs.artcraft.nixosModules.default
            inputs.vicinae.nixosModules.default
            inputs.silent-sddm.nixosModules.default
            ./hosts/${name}/configuration.nix

            home-manager.nixosModules.home-manager
            homeManagerModule
            {
              home-manager.sharedModules = [
                plasma-manager.homeModules.plasma-manager
                nix-flatpak.homeManagerModules.nix-flatpak
                # Replaces home-manager's own programs.vicinae module
                inputs.vicinae.homeManagerModules.default
              ];
            }
          ];
        };

      mkDarwin =
        name:
        nix-darwin.lib.darwinSystem {
          specialArgs = { inherit inputs; };
          modules = [
            nixpkgsModule
            ./hosts/${name}/darwin-configuration.nix

            home-manager.darwinModules.home-manager
            homeManagerModule
          ];
        };

      # Standalone home-manager, for machines whose OS this repo doesn't manage: other Linux
      # distros (WSL ones too) and Macs without nix-darwin. One output per user and system,
      # e.g. `olivia@x86_64-linux`. A machine with another username needs it added here.
      standaloneUsers = [
        "olivia"
        "olivi"
      ];
      # What each system gets: GUI apps only on x86_64 Linux (most of them are x86_64-only)
      standaloneHome = {
        x86_64-linux = ./home/linux;
        aarch64-linux = ./home/shared;
        aarch64-darwin = ./home/darwin;
      };
      mkHome =
        system: user:
        let
          inherit (lib.systems.elaborate system) isDarwin;
        in
        home-manager.lib.homeManagerConfiguration {
          pkgs = import (if isDarwin then nixpkgs-darwin else nixpkgs) {
            inherit system;
            config = nixpkgsConfig;
            inherit (nixpkgsModule.nixpkgs) overlays;
          };
          extraSpecialArgs = { inherit inputs; };
          modules = [
            standaloneHome.${system}
            ./home/standalone.nix
            {
              home.username = user;
              home.homeDirectory = "${if isDarwin then "/Users" else "/home"}/${user}";
            }
          ]
          # Non-NixOS distro: XDG paths, and GPU drivers for Nix GUI apps (`non-nixos-gpu-setup`)
          ++ lib.optional (!isDarwin) { targets.genericLinux.enable = true; };
        };

      # What `nix flake check` instantiates on each system: every machine, plus one standalone
      # home per system (the users differ only in their name)
      evalTargets = {
        x86_64-linux =
          map (host: host.config.system.build.toplevel.drvPath) (lib.attrValues self.nixosConfigurations)
          ++
            map
              (system: self.homeConfigurations."${lib.head standaloneUsers}@${system}".activationPackage.drvPath)
              [
                "x86_64-linux"
                "aarch64-linux"
              ];
        aarch64-darwin = map (host: host.system.drvPath) (lib.attrValues self.darwinConfigurations) ++ [
          self.homeConfigurations."${lib.head standaloneUsers}@aarch64-darwin".activationPackage.drvPath
        ];
      };
    in
    {
      # `nh os switch` on a NixOS machine (picks the config by hostname)
      nixosConfigurations = lib.genAttrs (lib.filter (name: !isMac name) hostNames) mkNixos;

      # `sudo darwin-rebuild switch --flake ~/nix-config` on a Mac (picks it by hostname)
      darwinConfigurations = lib.genAttrs (lib.filter isMac hostNames) mkDarwin;

      # `home-manager switch --flake ~/nix-config#<user>@<system>`
      homeConfigurations = lib.listToAttrs (
        lib.concatMap (
          user:
          map (system: lib.nameValuePair "${user}@${system}" (mkHome system user)) (
            lib.attrNames standaloneHome
          )
        ) standaloneUsers
      );

      # `nix build .#warp-cloudflare-gui`: the repo's own packages, from the system's package set
      # (overlays + unfree config applied)
      packages.${system} = {
        inherit (self.nixosConfigurations.desktop-olivia.pkgs)
          warp-cloudflare-gui
          obsidian-plugins
          vscode-marketplace
          pond-interface
          antigravity-cli
          antigravity-ide
          atomic-agent
          atomic-agent-desktop
          ;
      };

      # `nix fmt`: nixfmt over every .nix file except the generated ones
      formatter = forEachSystem (
        pkgs:
        pkgs.nixfmt-tree.override {
          settings.formatter.nixfmt.excludes = generated;
        }
      );

      # `nix flake check`: full evaluation of every machine and home for this system (instantiates
      # every .drv, builds nothing) plus lint. Cheap enough for CI, unlike building the systems.
      checks = forEachSystem (pkgs: {
        # A plain drvPath string would make this depend on every output in the build closure
        # (it started fetching sources); discarding that keeps only the .drv files themselves.
        toplevel-eval = pkgs.writeText "toplevel-drv" (
          lib.concatMapStringsSep "\n" builtins.unsafeDiscardOutputDependency
            evalTargets.${pkgs.stdenv.hostPlatform.system}
        );
        lint =
          pkgs.runCommand "lint"
            {
              nativeBuildInputs = [
                pkgs.statix
                pkgs.deadnix
                pkgs.nixfmt
              ];
            }
            ''
              cd ${self}
              statix check .
              files=$(find . -name '*.nix' ${lib.concatMapStringsSep " " (p: "! -path './${p}'") generated})
              deadnix --fail $files
              nixfmt --check $files
              touch $out
            '';
      });

      # `nix develop`: the tools above plus nvd (diff two system closures) and the nil LSP
      devShells = forEachSystem (pkgs: {
        default = pkgs.mkShell {
          packages = [
            pkgs.nixfmt-tree
            pkgs.statix
            pkgs.deadnix
            pkgs.nvd
            pkgs.nil
          ];
        };
      });
    };
}
