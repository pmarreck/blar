{ pkgs, zig, zigDeps, self, renderer }:
let
  elm = import ./elm { inherit pkgs; };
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
    # These loops only walk the bounded archive built inside peek.zig.
    substituteInPlace src/array.zig --replace-fail '0..index)' '0..@as(usize, @intCast(index)))'
    substituteInPlace src/dict.zig \
      --replace-fail '0..skip_count)' '0..@as(usize, @intCast(skip_count)))' \
      --replace-fail '0..self.count)' '0..@as(usize, @intCast(self.count)))'
    substituteInPlace src/peek.zig --replace-fail '0..count)' '0..@as(usize, @intCast(count)))'
    echo 'pub const enable_compression = false;' > options.zig
    cp ${./codec.zig} codec.zig
    cp ${./peek.zig} peek.zig
    zig build-exe -target wasm32-freestanding -O ReleaseSmall -fno-entry -rdynamic \
      --dep blip --dep archive -Mroot=codec.zig \
      --dep printable_binary --dep build_options -Mblip=src/blip.zig \
      --dep blip --dep build_options -Marchive=${../../src}/archive.zig \
      -Mbuild_options=options.zig -Mprintable_binary=vendor/printable_binary/printable_binary.zig \
      -femit-bin="$out"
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
    ${elm}/elm.min.js ${renderer.source} ${../../LICENSE} ${ghosttyLicense} ${zigLicense} \
    ${elm}/LineEditor-LICENSE ${elm}/Elm-LICENSE
  ln "$out/README.html" "$out/index.html"
''
