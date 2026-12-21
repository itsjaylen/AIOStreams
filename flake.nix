{
  description = "AIOStreams - One addon for all your Stremio sources, debrid services, and Usenet";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixpkgs-unstable";
  };

  outputs =
    {
      self,
      nixpkgs,
    }:
    let
      supportedSystems = [
        "x86_64-linux"
        "aarch64-linux"
        "x86_64-darwin"
        "aarch64-darwin"
      ];

      forAllSystems = f: nixpkgs.lib.genAttrs supportedSystems (system: f nixpkgs.legacyPackages.${system});

      mkPackages =
        pkgs:
        let
          impersonate = pkgs.callPackage ./nix/impersonate.nix {
            buildGoModule = pkgs.buildGo126Module or pkgs.buildGoModule;
          };
          aiostreams-engine = pkgs.callPackage ./nix/engine.nix { };
          aiostreams = pkgs.callPackage ./nix/package.nix {
            nodejs = pkgs.nodejs_24;
            pnpm = pkgs.pnpm_11 or pkgs.pnpm;
            rev = self.shortRev or self.dirtyShortRev or "unknown";
            lastModifiedDate = self.lastModifiedDate or null;
            inherit impersonate aiostreams-engine;
          };
          aiostreams-desktop = pkgs.callPackage ./nix/desktop.nix {
            nodejs = pkgs.nodejs_24;
            pnpm = pkgs.pnpm_11 or pkgs.pnpm;
            pnpmDeps = aiostreams.pnpmDeps;
            rev = self.shortRev or self.dirtyShortRev or "unknown";
          };
        in
        {
          inherit
            impersonate
            aiostreams-engine
            aiostreams
            aiostreams-desktop
            ;
          default = aiostreams;
        };
    in
    {
      packages = forAllSystems mkPackages;

      overlays.default = final: _prev: {
        inherit (mkPackages final)
          impersonate
          aiostreams-engine
          aiostreams
          aiostreams-desktop
          ;
      };

      nixosModules = {
        aiostreams = import ./nix/module.nix self;
        default = self.nixosModules.aiostreams;
      };
    };
}
