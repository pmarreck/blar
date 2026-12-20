{ pkgs, zig, zigDeps, self }:
let
  ghostty = pkgs.fetchurl {
    url = "https://registry.npmjs.org/ghostty-web/-/ghostty-web-0.4.0.tgz";
    hash = "sha256-kL9HO2x/Q6teUu6Y2CleBPscawe5KOl5VInfHoy4gC4=";
  };
  ghosttyLicense = pkgs.fetchurl {
    url = "https://raw.githubusercontent.com/ghostty-org/ghostty/ef34846e7d3b73c50fee4a9160528ffdc3df6539/LICENSE";
    hash = "sha256-OGIRhz5begL2Y65Net+WKFmZ+RYI+PnzH+z9D0CV5vE=";
  };
  zigLicense = pkgs.fetchurl {
    url = "https://codeberg.org/ziglang/zig/raw/tag/0.16.0/LICENSE";
    hash = "sha256-XFN9aFPgBSmKKF1QjP+axxks6iNXbIQNSFsrWGp/8Xc=";
  };
  codec = pkgs.runCommand "blar-length.wasm" { nativeBuildInputs = [ zig ]; } ''
    export ZIG_GLOBAL_CACHE_DIR="$TMPDIR/cache"
    tar xzf ${zigDeps}/p/blip-*.tar.gz --strip-components=1
    # v3.1.0 assumes 64-bit usize in the extended-length branch. Our
    # adapter rejects extended headers before decode. Type-check that
    # unreachable branch for wasm32 too, in this private build copy only.
    substituteInPlace src/blip.zig --replace-fail \
      'L |= @as(usize, next & 0x7F) << shift;' \
      'if (shift >= 32) return Error.Overflow; L |= @as(usize, next & 0x7F) << @intCast(shift);'
    zig build-exe -target wasm32-freestanding -O ReleaseSmall -fno-entry -rdynamic \
      --dep blip -Mroot=${./codec.zig} -Mblip=src/blip.zig -femit-bin="$out"
  '';
in
pkgs.runCommand "blar-guide" {
  nativeBuildInputs = [ pkgs.nodejs pkgs.pandoc pkgs.resvg ];
  revision = self.rev or "working tree";
  count = toString (self.revCount or 0);
} ''
  tar xzf ${ghostty}
  mkdir "$out"
  resvg --skip-system-fonts --use-fonts-dir ${pkgs.dejavu_fonts}/share/fonts/truetype \
    ${./preview.svg} "$out/preview.png"
  node ${./generate.mjs} ${./.} ${../../README.md} ${codec} \
    ${../../LICENSE} ${ghosttyLicense} ${zigLicense}
  ln "$out/README.html" "$out/index.html"
''
