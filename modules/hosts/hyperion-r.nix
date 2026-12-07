{
  inputs,
  lib,
  config,
  ...
}:
let
  homeModules = config.flake.homeModules;
  homeProfiles = config.flake.homeProfiles;
  darwinModules = config.flake.darwinModules;
  specialArgs = {
    inputs = removeAttrs inputs [ "self" ];
  };
in
{
  flake.darwinConfigurations.hyperion-r = inputs.darwin.lib.darwinSystem {
    inherit specialArgs;
    modules = [
      inputs.home-manager.darwinModules.home-manager
      inputs.determinate.darwinModules.default
      darwinModules.base
      ({ pkgs, ... }: {
        nixpkgs = {
          hostPlatform = "aarch64-darwin";
          config.allowUnfree = true;
          overlays = [
            (_final: prev: {
              direnv = prev.direnv.overrideAttrs (_: {
                doCheck = false;
              });
              # Allow Hadolint's dependencies to use GHC's bundled libraries.
              hadolint = prev.haskell.lib.compose.justStaticExecutables (
                prev.haskellPackages.hadolint.override {
                  language-docker = prev.haskell.lib.compose.overrideCabal (old: {
                    postPatch = (old.postPatch or "") + ''
                      substituteInPlace language-docker.cabal \
                        --replace-fail '&& <1.14' '&& <1.15'
                    '';
                  }) prev.haskellPackages.language-docker;
                  spdx = prev.haskell.lib.compose.overrideCabal (old: {
                    postPatch = (old.postPatch or "") + ''
                      substituteInPlace spdx.cabal \
                        --replace-fail '^>=3.12.1.0 || ^>=3.16.1.0' '^>=3.12.1.0 || ^>=3.14.2.0 || ^>=3.16.1.0'
                    '';
                  }) prev.haskellPackages.spdx;
                }
              );
            })
          ];
        };

        # Determinate Nix owns the daemon and /etc/nix/nix.conf on this host
        # (implies nix.enable = false). Extra settings go to nix.custom.conf.
        determinateNix = {
          enable = true;
          customSettings = {
            extra-substituters = [ "https://claude-code.cachix.org" ];
            extra-trusted-public-keys = [
              "claude-code.cachix.org-1:YeXf2aNu7UTX8Vwrze0za1WEDS+4DuI2kVeWEE4fsRk="
            ];
          };
          # Upstream nixpkgs `darwin.linux-builder` (QEMU VM) for aarch64-linux
          # builds and NixOS tests. Determinate's Native Linux Builder is
          # disabled by this option.
          nixosVmBasedLinuxBuilder = {
            enable = true;
            # Defaults to one slot per core; cap it so each build gets more
            # cores and memory instead.
            maxJobs = 2;
            # Wipe the qcow2 on every start. Its writable store overlay
            # persists across rebuilds while the read-only store image under
            # it is regenerated, and the two drift until services (dbus,
            # firewall, sshd) fail to start and the builder can no longer
            # rebuild itself. Outputs are copied back to the host, so only
            # the guest-side cache is lost.
            ephemeral = true;
            config = {
              virtualisation = {
                cores = 6;
                darwin-builder = {
                  memorySize = 12 * 1024;
                  # Image is recreated each boot (ephemeral), so this applies
                  # on the next restart.
                  diskSize = 50 * 1024;
                };
              };
              # The builder profile already GCs mid-build, but at 1G/3G free —
              # not enough headroom for two concurrent builds.
              nix.settings = {
                min-free = lib.mkForce (5 * 1024 * 1024 * 1024);
                max-free = lib.mkForce (15 * 1024 * 1024 * 1024);
              };
            };
          };
        };

        users.users.zorbik = {
          home = "/Users/zorbik";
          isHidden = false;
          shell = pkgs.zsh;
        };

        homebrew = {
          brews = [
            "gnu-sed"
            "libfido2"
            "openssh"
          ];
          casks = [
            "1password"
            "balenaetcher"
            "brave-browser"
            "claude"
            "chatgpt"
            "docker-desktop"
            "ghostty"
            "libreoffice"
            "proton-drive"
            "proton-mail"
            "slack"
            "spotify"
            "tailscale-app"
            "winbox"
            "wireshark-app"
            "discord"
          ];
        };

        networking = {
          computerName = "hyperion-r";
          hostName = "hyperion-r";
          localHostName = "hyperion-r";

          applicationFirewall = {
            enable = true;
            enableStealthMode = false;
            allowSigned = true;
            allowSignedApp = true;
            blockAllIncoming = true;
          };
        };

        # Tailscale is owned by the GUI app (tailscale-app cask, macsys
        # network extension). Don't also run nix-darwin's tailscaled: two
        # daemons fight over utun routes and DNS.

        environment = {
          systemPackages = with pkgs; [
            jdk21_headless
            jdk17_headless
          ];
          shellAliases = {
            java21 = "${pkgs.jdk21_headless}/bin/java";
            java17 = "${pkgs.jdk17_headless}/bin/java";
          };
          variables = {
            JAVA_HOME = "${pkgs.jdk21_headless}";
          };
        };

        programs = {
          _1password.enable = true;
          zsh.enable = true;
        };

        system = {
          stateVersion = 6;
          primaryUser = "zorbik";
          defaults.dock.persistent-apps = [
            # Zen comes from home-manager (zen-browser module), not Homebrew.
            { app = "/Users/zorbik/Applications/Home Manager Apps/Zen Browser (Beta).app"; }
            { app = "/Applications/Ghostty.app"; }
            { app = "/Applications/Claude.app"; }
            { app = "/Applications/Discord.app"; }
            { app = "/Applications/Proton Mail.app"; }
            { app = "/Applications/Spotify.app"; }
            { app = "/Applications/1Password.app"; }
            { app = "/System/Applications/System Settings.app"; }
            { spacer.small = true; }
          ];
        };

        home-manager.useGlobalPkgs = true;
        home-manager.useUserPackages = true;
        home-manager.backupFileExtension = "hm-bak";
        home-manager.extraSpecialArgs = specialArgs;
        home-manager.users.zorbik = {
          imports = builtins.attrValues homeModules ++ [
            inputs.catppuccin.homeModules.catppuccin
            homeProfiles.zorbik-common
            homeProfiles.zorbik-darwin
          ];
        };
      })
    ];
  };
}
