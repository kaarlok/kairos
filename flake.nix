{
  description = "Tiny Tapeout IHP (ttihp27a) project: simulation, testing and local hardening";

  nixConfig = {
    extra-substituters = [ "https://nix-cache.fossi-foundation.org" ];
    extra-trusted-public-keys = [
      "nix-cache.fossi-foundation.org:3+K59iFwXqKsL7BNu6Guy0v+uTlwsxYQxjspXzqLYQs="
    ];
  };

  # Same LibreLane version the ttihp27a GDS action uses for ihp-sg13cmos5l.
  inputs.librelane.url = "github:librelane/librelane/3.1.0.dev4";

  outputs =
    { librelane, ... }:
    let
      systems = [
        "x86_64-linux"
        "aarch64-linux"
      ];
      forAllSystems = f: librelane.inputs.nix-eda.inputs.nixpkgs.lib.genAttrs systems f;
    in
    {
      devShells = forAllSystems (
        system:
        let
          # nixpkgs + nix-eda + librelane overlays, so tool versions match LibreLane's.
          pkgs = librelane.legacyPackages.${system};

          # One interpreter for tt_tool.py, `python -m librelane` and cocotb.
          python = pkgs.python3.withPackages (
            ps: with ps; [
              ps.librelane # explicit: the flake input `librelane` would shadow `with ps`
              # test/requirements.txt
              cocotb
              pytest
              # tt-support-tools/requirements.txt
              cairosvg
              chevron
              configupdater
              gdstk
              gitpython
              klayout
              matplotlib
              mistune
              pillow
              numpy
              python-frontmatter
              pyyaml
              requests
            ]
          );

          # tt_tool.py calls yowasp-yosys (not in nixpkgs); native yosys is equivalent.
          yowasp-yosys = pkgs.writeShellScriptBin "yowasp-yosys" ''exec ${pkgs.yosys}/bin/yosys "$@"'';
        in
        {
          default = pkgs.mkShell {
            packages = [
              python
              yowasp-yosys
            ]
            ++ python.pkgs.librelane.includedTools
            ++ (with pkgs; [
              git
              gnumake
              mpremote # tt_tool.py demo-board commands
              gtkwave
              verible
              librsvg # rsvg-convert for --create-png
              pngquant
            ]);

            shellHook = ''
              export PDK=ihp-sg13cmos5l
              export PDK_ROOT="''${PDK_ROOT:-$HOME/.ciel}"
            '';
          };
        }
      );
    };
}
