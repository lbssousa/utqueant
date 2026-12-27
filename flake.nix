{
  description = "UtQueant: modern music notation for LuaLaTeX, at home with chant";

  nixConfig = {
    extra-substituters = [ "https://lbssousa-texlive.cachix.org" ];
    extra-trusted-public-keys = [ "lbssousa-texlive.cachix.org-1:uRToqIsCIAfEOw+7I9q2CGyL5BOLJTFtBf1bJR/ut9Q=" ];
  };

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    texlive-nix = {
      url = "github:lbssousa/texlive-nix";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs =
    { nixpkgs, texlive-nix, ... }:
    let
      systems = [ "x86_64-linux" "aarch64-linux" ];
      forAllSystems = f: nixpkgs.lib.genAttrs systems (system: f nixpkgs.legacyPackages.${system});
      fontsFor = pkgs: {
        bravura = pkgs.callPackage ./nix/smufl-font.nix {
          pname = "bravura";
          version = "1.482";
          owner = "steinbergmedia";
          repo = "bravura";
          rev = "37b194378b710cc40e406ab6c4b07608bb9548ae";
          hash = "sha256-O2OtNANT35det7TE4MqEbiUbFdzCwf9VKeOgC8QBoR4=";
          otf = "redist/otf/Bravura.otf";
          metadata = "redist/Bravura.json";
          docs = [ "redist/OFL.txt" "redist/FONTLOG.txt" ];
        };
        leland = pkgs.callPackage ./nix/smufl-font.nix {
          pname = "leland";
          version = "0.80";
          owner = "MuseScoreFonts";
          repo = "Leland";
          rev = "d91cf5d21045e2c294541676ad386b7ffb4ac881";
          hash = "sha256-0xZnlosTxeilSBmTfnug8Dv+M11cfIHb0yFYRs3OmR0=";
          otf = "Leland.otf";
          metadata = "leland_metadata.json";
          docs = [ "LICENSE.txt" "FONTLOG.txt" ];
        };
      };
    in
    {
      packages = forAllSystems fontsFor;

      devShells = forAllSystems (
        pkgs:
        let
          fonts = fontsFor pkgs;
          tl = texlive-nix.legacyPackages.${pkgs.stdenv.hostPlatform.system}.texlive;
          shell = musicFonts: pkgs.mkShell {
            packages = [
              (tl.withPackages (ps: [
                ps.scheme-basic
                ps.collection-latexrecommended
                ps.luatex
                ps.luaotfload
                ps.fontspec
                ps.ebgaramond
                ps.fontaxes
                ps.mweights
                ps.xkeyval
                ps.memoir
                ps.beamer
                ps.gregoriotex
                ps.luacolor
                ps.luatexbase
                ps.ctablestack
                ps.luamplib
                ps.xstring
              ] ++ musicFonts))
              pkgs.poppler-utils
              pkgs.just
            ];
            shellHook = ''
              export UTQUEANT_SHELL=nix
              root=$(git rev-parse --show-toplevel 2>/dev/null || pwd)
              export TEXINPUTS="$root/tex//:$root/data//:"
              export LUAINPUTS="$root/lua//:"
            '';
          };
        in
        {
          default = shell [ fonts.bravura fonts.leland ];
          # each font package must work without the other one
          only-bravura = shell [ fonts.bravura ];
          only-leland = shell [ fonts.leland ];
        }
      );
    };
}
