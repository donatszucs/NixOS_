{
  description = "Quickflow - Desktop Environment Shell & Peripheral Suite";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
  };

  outputs = { self, nixpkgs }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f system nixpkgs.legacyPackages.${system});
    in
    {
      packages = forAllSystems (system: pkgs:
        let
          mouse-monitor = pkgs.rustPlatform.buildRustPackage {
            pname = "mouse_monitor";
            version = "0.1.0";
            src = ./scripts/peripherial_monitor;
            cargoLock = {
              lockFile = ./scripts/peripherial_monitor/Cargo.lock;
            };
            cargoBuildFlags = [ "-p" "mouse_monitor" ];
            nativeBuildInputs = [ pkgs.pkg-config ];
            buildInputs = [ pkgs.udev ];
            doCheck = false;
          };

          light-controller = pkgs.rustPlatform.buildRustPackage {
            pname = "light_controller";
            version = "0.1.0";
            src = ./scripts/peripherial_monitor;
            cargoLock = {
              lockFile = ./scripts/peripherial_monitor/Cargo.lock;
            };
            cargoBuildFlags = [ "-p" "light_controller" ];
            nativeBuildInputs = [ pkgs.pkg-config ];
            buildInputs = [ pkgs.udev pkgs.aws-lc ];
            doCheck = false;
          };

          phone-monitor = pkgs.rustPlatform.buildRustPackage {
            pname = "phone_monitor";
            version = "0.1.0";
            src = ./scripts/peripherial_monitor;
            cargoLock = {
              lockFile = ./scripts/peripherial_monitor/Cargo.lock;
            };
            cargoBuildFlags = [ "-p" "phone_monitor" ];
            nativeBuildInputs = [ pkgs.pkg-config ];
            buildInputs = [ pkgs.udev ];
            doCheck = false;
          };

          runtimeDeps = with pkgs; [
            mouse-monitor
            light-controller
            phone-monitor

            wireplumber
            pipewire
            pwvucontrol

            ddcutil
            wlsunset

            hyprland
            hyprpaper
            wl-clipboard
            cliphist
            wtype
            wvkbd
            fd
            xdg-utils

            ffmpeg
            bluez
            networkmanager
            overskride
            rbw

            nodejs
            jq
            libnotify
            procps
            coreutils
            gawk
            findutils
            bash
          ];

          quickflux-wrapped = pkgs.symlinkJoin {
            name = "quickflux";
            paths = [ pkgs.quickshell ];
            buildInputs = [ pkgs.makeWrapper ];
            postBuild = ''
              wrapProgram $out/bin/quickshell \
                --prefix PATH : ${pkgs.lib.makeBinPath runtimeDeps} \
                --prefix QT_PLUGIN_PATH : "${pkgs.kdePackages.qtimageformats}/${pkgs.qt6.qtbase.qtPluginPrefix}"
              ln -s $out/bin/quickshell $out/bin/quickflux
            '';
          };

          # Run local shell.qml if present; otherwise run default config.
          quickflux-runner = pkgs.writeShellScriptBin "quickflux-runner" ''
            if [ $# -gt 0 ]; then
              exec ${quickflux-wrapped}/bin/quickshell "$@"
            elif [ -f "./shell.qml" ]; then
              exec ${quickflux-wrapped}/bin/quickshell --path .
            else
              exec ${quickflux-wrapped}/bin/quickshell
            fi
          '';

          # Immutable store package with bundled QML assets.
          quickflux-bundle = pkgs.stdenv.mkDerivation {
            pname = "quickflux-bundle";
            version = "0.1.0";
            src = ./.;

            nativeBuildInputs = [ pkgs.makeWrapper ];

            installPhase = ''
              mkdir -p $out/share/quickflux
              cp -r . $out/share/quickflux/

              mkdir -p $out/bin
              makeWrapper ${quickflux-wrapped}/bin/quickshell $out/bin/quickflux-desktop \
                --add-flags "--path $out/share/quickflux"
            '';
          };
        in
        {
          default = quickflux-wrapped;
          quickflux = quickflux-wrapped;
          quickshell = quickflux-wrapped; # Backward compatibility alias.
          quickflux-runner = quickflux-runner;
          quickflux-bundle = quickflux-bundle;
          mouse-monitor = mouse-monitor;
          light-controller = light-controller;
          phone-monitor = phone-monitor;
          peripheral-monitor = mouse-monitor; # Backward compatibility alias.
        }
      );

      apps = forAllSystems (system: pkgs:
        let
          pkgs_system = self.packages.${system};
        in
        {
          default = {
            type = "app";
            program = "${pkgs_system.quickflux-runner}/bin/quickflux-runner";
            meta.description = "Launch Quickflow desktop shell";
          };
          quickflux = {
            type = "app";
            program = "${pkgs_system.quickflux}/bin/quickflux";
            meta.description = "Run wrapped Quickflow binary";
          };
          quickshell = {
            type = "app";
            program = "${pkgs_system.quickshell}/bin/quickshell";
            meta.description = "Run wrapped Quickshell binary";
          };
          mouse-monitor = {
            type = "app";
            program = "${pkgs_system.mouse-monitor}/bin/mouse_monitor";
            meta.description = "Run Keychron mouse battery monitor daemon";
          };
          light-controller = {
            type = "app";
            program = "${pkgs_system.light-controller}/bin/light_controller";
            meta.description = "Run Tapo light controller daemon";
          };
          phone-monitor = {
            type = "app";
            program = "${pkgs_system.phone-monitor}/bin/phone_monitor";
            meta.description = "Run KDE Connect phone monitor daemon";
          };
        }
      );

      devShells = forAllSystems (system: pkgs:
        let
          pkgs_system = self.packages.${system};
        in
        {
          default = pkgs.mkShell {
            nativeBuildInputs = [ pkgs.pkg-config pkgs.makeWrapper ];
            buildInputs = with pkgs; [
              cargo
              rustc
              udev
              nodejs
              quickshell
              qt6.qtshadertools
            ];
          };
        }
      );

      nixosModules.default = { config, lib, pkgs, ... }:
        let
          system = pkgs.stdenv.hostPlatform.system;
          qfPkg = self.packages.${system}.quickflux;
          mmPkg = self.packages.${system}.mouse-monitor;
          lcPkg = self.packages.${system}.light-controller;
          pmPkg = self.packages.${system}.phone-monitor;
        in
        {
          environment.systemPackages = [
            qfPkg
            mmPkg
            lcPkg
            pmPkg
          ];

          # Grant user udev access to Keychron VID 0x3434 hidraw devices.
          services.udev.extraRules = ''
            KERNEL=="hidraw*", SUBSYSTEM=="hidraw", ATTRS{idVendor}=="3434", MODE="0666", TAG+="uaccess"
          '';

          systemd.user.services.mouse-monitor = {
            description = "Keychron Mouse Battery Monitor";
            wantedBy = [ "graphical-session.target" ];
            after = [ "graphical-session.target" ];
            serviceConfig = {
              ExecStart = "${mmPkg}/bin/mouse_monitor";
              Restart = "always";
              RestartSec = 3;
            };
          };

          systemd.user.services.light-controller = {
            description = "Tapo Light Controller";
            wantedBy = [ "graphical-session.target" ];
            after = [ "graphical-session.target" ];
            serviceConfig = {
              ExecStart = "${lcPkg}/bin/light_controller";
              EnvironmentFile = "-%h/.config/peripheral-monitor/tapo.env";
              Restart = "always";
              RestartSec = 3;
            };
          };

          systemd.user.services.phone-monitor = {
            description = "KDE Connect Phone Monitor";
            wantedBy = [ "graphical-session.target" ];
            after = [ "graphical-session.target" ];
            serviceConfig = {
              ExecStart = "${pmPkg}/bin/phone_monitor daemon";
              Restart = "always";
              RestartSec = 3;
            };
          };
        };

      nixosModules.quickflux = self.nixosModules.default;

      homeManagerModules.default = { config, lib, pkgs, ... }:
        let
          system = pkgs.stdenv.hostPlatform.system;
          qfPkg = self.packages.${system}.quickflux;
          mmPkg = self.packages.${system}.mouse-monitor;
          lcPkg = self.packages.${system}.light-controller;
          pmPkg = self.packages.${system}.phone-monitor;
        in
        {
          home.packages = [
            qfPkg
            mmPkg
            lcPkg
            pmPkg
          ];

          systemd.user.services.mouse-monitor = {
            Unit = {
              Description = "Keychron Mouse Battery Monitor";
              After = [ "graphical-session.target" ];
            };
            Install = {
              WantedBy = [ "graphical-session.target" ];
            };
            Service = {
              ExecStart = "${mmPkg}/bin/mouse_monitor";
              Restart = "always";
              RestartSec = 3;
            };
          };

          systemd.user.services.light-controller = {
            Unit = {
              Description = "Tapo Light Controller";
              After = [ "graphical-session.target" ];
            };
            Install = {
              WantedBy = [ "graphical-session.target" ];
            };
            Service = {
              ExecStart = "${lcPkg}/bin/light_controller";
              EnvironmentFile = "-%h/.config/peripheral-monitor/tapo.env";
              Restart = "always";
              RestartSec = 3;
            };
          };

          systemd.user.services.phone-monitor = {
            Unit = {
              Description = "KDE Connect Phone Monitor";
              After = [ "graphical-session.target" ];
            };
            Install = {
              WantedBy = [ "graphical-session.target" ];
            };
            Service = {
              ExecStart = "${pmPkg}/bin/phone_monitor daemon";
              Restart = "always";
              RestartSec = 3;
            };
          };
        };

      homeManagerModules.quickflux = self.homeManagerModules.default;
    };
}
