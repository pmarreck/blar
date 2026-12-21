# Offline, sandboxed production build of the length inspector with nixpkgs' Elm.
#
# elm-srcs.nix pins every package elm.json names. Regenerate it whenever
# elm.json changes (`elm2nix convert > elm-srcs.nix`). Evaluation fails if it is
# stale or if elm.json's "elm-version" differs from nixpkgs' compiler; see
# nix/elm-home.nix. checks.nix runs the formatter, tests and elm-review.
{ pkgs }:
let
  elm = pkgs.elmPackages.elm;
  editor = import ./editor.nix { inherit pkgs; };
in
pkgs.stdenvNoCC.mkDerivation {
  pname = "blar-guide";
  version = "0.1.0";
  src = pkgs.lib.fileset.toSource {
    root = ./.;
    fileset = pkgs.lib.fileset.unions [ ./elm.json ./src ];
  };
  nativeBuildInputs = [ elm pkgs.uglify-js ];
  buildPhase = import ./nix/elm-home.nix {
    inherit pkgs elm;
    projects = [{ elmJson = ./elm.json; sources = import ./elm-srcs.nix; }];
  } + ''
    export GHCRTS=-N2
    cp ${editor.source} src/LineEditor.elm
    elm make src/Main.elm --optimize --output=elm.js
    uglifyjs elm.js --compress "pure_funcs=[F2,F3,F4,F5,F6,F7,F8,F9,A2,A3,A4,A5,A6,A7,A8,A9],pure_getters,keep_fargs=false,unsafe_comps,unsafe" \
      | uglifyjs --mangle --output elm.min.js
  '';
  installPhase = ''
    mkdir -p $out
    cp elm.min.js $out/
    cp ${editor.license} $out/LineEditor-LICENSE
    for pkg in browser core html json time url virtual-dom; do
      echo "elm/$pkg" >> "$out/Elm-LICENSE"
      cat "$ELM_HOME"/${elm.version}/packages/elm/"$pkg"/*/LICENSE >> "$out/Elm-LICENSE"
    done
  '';
}
