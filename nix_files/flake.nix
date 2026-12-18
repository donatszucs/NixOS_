{
  description = "Nixos config flake";

  inputs = {
    nixpkgs.url = "github:nixos/nixpkgs/nixos-unstable";

    home-manager = {
      url = "github:nix-community/home-manager";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    zen-browser = {
      url = "github:youwen5/zen-browser-flake";
      inputs.nixpkgs.follows = "nixpkgs";
    };

    quickflux = {
      url = "path:../dotfiles/quickshell";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    inputs:
    let
      system = "x86_64-linux";
      pkgs = inputs.nixpkgs.legacyPackages.${system};
    in
    {
      packages.${system} = {
        default = inputs.quickflux.packages.${system}.default;
        quickflux = inputs.quickflux.packages.${system}.quickflux;
        peripheral-monitor = inputs.quickflux.packages.${system}.peripheral-monitor;
        mouse-monitor = inputs.quickflux.packages.${system}.mouse-monitor;
        light-controller = inputs.quickflux.packages.${system}.light-controller;
        phone-monitor = inputs.quickflux.packages.${system}.phone-monitor;
      };

      nixosConfigurations.doni = inputs.nixpkgs.lib.nixosSystem {
        specialArgs = {
          inherit inputs;
        };
        modules = [
          inputs.quickflux.nixosModules.default
          ./configuration.nix
        ];
      };

      devShells.${system}.default = pkgs.mkShell {
        buildInputs = with pkgs; [
          cargo
          rustc
          gcc
          pkg-config
          systemd
        ];
      };
    };
}
