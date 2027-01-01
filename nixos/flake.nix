{
  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    rofi-themer = {
      url = "github:IVSOP/Rofi-Themer/main";
      flake = false;
    };
    backup-parser = {
      url = "github:IVSOP/backup_parser";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    herdr-mods = {
      url = "git+https://github.com/IVSOP/herdr-mods.git?ref=master";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    steam-controller-status = {
      url = "github:IVSOP/steam_controller_status";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    lanzaboote = {
      url = "github:nix-community/lanzaboote";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    nix4vscode = {
      url = "github:nix-community/nix4vscode";
      inputs.nixpkgs.follows = "nixpkgs";
    };
    # Keep Hyprland and its portal on the same package set without updating
    # the rest of the system. hy3 must build against that exact Hyprland.
    nixpkgs-hyprland.url = "github:NixOS/nixpkgs/d5cc6833999746cffdfe0598f7bc801a57b887a9";
    hy3 = {
      # Custom indicator-0.57 source, built against the pinned Hyprland 0.57.2.
      url = "github:IVSOP/hy3/a4c8154710a941a683afbd46731503ed92551817";
      flake = false;
    };
  };

  outputs =
    inputs@{ nixpkgs, nixpkgs-hyprland, ... }:
    let
      system = "x86_64-linux";

      mkX86System =
        module:
        nixpkgs.lib.nixosSystem {
          inherit system;
          specialArgs = { inherit inputs; };
          modules = [
            module
            ./modules/openssh.nix
          ];
        };

      serverSource = builtins.path {
        path = ./.;
        name = "rock-server-configuration";
        filter = path: type: builtins.baseNameOf path != ".git";
      };
      rock4Config = nixpkgs.lib.nixosSystem {
        system = "aarch64-linux";
        specialArgs = { inherit serverSource; };
        modules = [
          ./images/rock-server.nix
          ./modules/openssh.nix
        ];
      };
      rock4ConfigForX86Build = rock4Config.extendModules {
        modules = [
          ({ lib, pkgs, ... }: {
            boot.kernelPackages = lib.mkForce (
              pkgs.linuxPackagesFor nixpkgs.legacyPackages.${system}.pkgsCross.aarch64-multiplatform.linux
            );
          })
        ];
      };

    in
    {
      lib.manualPins =
        let
          pins = import ./pins.nix;
          inherit (import ./profiles/workstation/overlays.nix inputs) hy3Overlay;
          fromInput = name: component: version: {
            inherit component;
            inherit version;
            revision = inputs.${name}.rev;
            location = "flake.nix (${name})";
          };
          hyprlandPkgs = nixpkgs-hyprland.legacyPackages.${system};
        in
        [
          (fromInput "nixpkgs-hyprland" "Hyprland" hyprlandPkgs.hyprland.version)
          {
            component = "Hyprland portal";
            version = hyprlandPkgs.xdg-desktop-portal-hyprland.version;
            revision = nixpkgs-hyprland.rev;
            location = "flake.nix (nixpkgs-hyprland)";
          }
          (fromInput "hy3" "hy3" (hy3Overlay hyprlandPkgs { }).hy3.version)
          {
            component = "Codex CLI";
            version = pins.codex.version;
            revision = "";
            location = "pins.nix (version and release hashes)";
          }
          {
            component = "Tracy";
            version = pins.tracy.version;
            revision = "";
            location = "pins.nix";
          }
        ]
        ++ nixpkgs.lib.optional (pins ? openssh) {
          component = "OpenSSH";
          version = pins.openssh.version;
          revision = "";
          location = "pins.nix (version and release hash)";
        };

      nixosConfigurations = {
        IVPC = mkX86System ./hosts/IVPC;
        VM = mkX86System ./hosts/VM;
        ivX13 = mkX86System ./hosts/ivX13;
        server = mkX86System ./hosts/server;
        rock-server = rock4Config;
      };

      packages.aarch64-linux = {
        server = rock4Config.config.system.build.toplevel;
        server-image = rock4Config.config.system.build.sdImage;
      };

      packages.${system} = {
        # x86 builders can select the image using ARM binfmt or a remote builder.
        server-image = rock4ConfigForX86Build.config.system.build.sdImage;
        iso = (mkX86System ./images/pc-installer.nix).config.system.build.isoImage;
      };
    };
}
