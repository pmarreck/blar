{ pkgs }:
let
  base = "https://raw.githubusercontent.com/pmarreck/xattr_stream/9bc6368c499c60d5c1f307ad6afacb800ba555a2/web/shared/ghostty/v1";
  fetch = name: hash: pkgs.fetchurl { url = "${base}/${name}"; inherit hash; };
  source = fetch "ghostty.mjs" "sha256-4sC0jIh7OLUTU6kNE2cW43DKs7nJf4/pnHjfZ3X5mZI=";
  frames = fetch "frames.mjs" "sha256-aIaC/F1UfAqbbsEfs9tyN+wVppqRdd6cUPbwopE0Ick=";
  check = fetch "renderer-check.mjs" "sha256-VTvg0TzjEjCL4CJZ9m3s5yh2IRkfZhgj972G3AmzjqM=";
in {
  inherit source;
  # The browser check reads its two siblings relative to import.meta.url.
  tests = pkgs.runCommand "blar-renderer-tests" {} ''
    mkdir "$out"
    cp ${source} "$out/ghostty.mjs"
    cp ${frames} "$out/frames.mjs"
    cp ${check} "$out/renderer-check.mjs"
  '';
}
