{
  description = "blar: BLAR archive format and tool, built on BLIP";

  inputs = {
    nixpkgs.url = "github:NixOS/nixpkgs/nixos-unstable";
    flake-utils.url = "github:numtide/flake-utils";
    zig-overlay = {
      url = "github:mitchellh/zig-overlay";
      inputs.nixpkgs.follows = "nixpkgs";
    };
  };

  outputs = { self, nixpkgs, flake-utils, zig-overlay }:
    flake-utils.lib.eachDefaultSystem (system:
      let
        pkgs = nixpkgs.legacyPackages.${system};
        zig = zig-overlay.packages.${system}."0.16.0";
        pname = "blar";
        version = "3.0.0";
        isDarwin = pkgs.stdenv.isDarwin;
        # Keep documentation edits out of native package and unit-test inputs.
        nativeSource = pkgs.lib.fileset.toSource {
          root = ./.;
          fileset = pkgs.lib.fileset.unions [
            ./build.zig ./build.zig.zon ./src ./vendor ./tests/cli/package_test
          ];
        };

        zigDepsHash = "sha256-l1P5b7/M6qCIVxHeOnNXL7cyx9ZIEWXG/Mh2IklJVpo=";

        zigDeps = pkgs.stdenv.mkDerivation {
          pname = "${pname}-zig-deps";
          inherit version;
          src = nativeSource;
          nativeBuildInputs = with pkgs; [ zig git cacert ];
          outputHashMode = "recursive";
          outputHashAlgo = "sha256";
          outputHash = zigDepsHash;
          dontPatchShebangs = true;
          buildPhase = ''
            export HOME=$TMPDIR
            export ZIG_GLOBAL_CACHE_DIR=$TMPDIR/zig-cache
            mkdir -p $ZIG_GLOBAL_CACHE_DIR
            export SSL_CERT_FILE=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
            export GIT_SSL_CAINFO=${pkgs.cacert}/etc/ssl/certs/ca-bundle.crt
            zig build --fetch=all
          '';
          installPhase = ''
            mkdir -p $out
            cp -r $TMPDIR/zig-cache/p $out/p
          '';
          dontFixup = true;
        };
        renderer = import ./docs/guide/renderer.nix { inherit pkgs; };
        guide = import ./docs/guide { inherit pkgs zig zigDeps self renderer; };
      in {
        packages.guide = guide;
        checks.elm = import ./docs/guide/elm/checks.nix { inherit pkgs; };
        checks.guide = pkgs.runCommand "blar-guide-tests" {
          nativeBuildInputs = [ pkgs.nodejs ];
        } ''
          mkdir -p .github/workflows tests
          ln -s ${./.github/workflows/flakehub-publish-rolling.yml} .github/workflows/flakehub-publish-rolling.yml
          ln -s ${./tests/readme.mjs} tests/readme.mjs
          node tests/readme.mjs ${guide}
          touch "$out"
        '';
        devShells.default = pkgs.mkShell {
          BLAR_RENDERER_CHECK = "${renderer.tests}/renderer-check.mjs";
          buildInputs = with pkgs; [
            zig
            hyperfine
            libjxl
            zlib
            luajit
            jq
            unzip
            coreutils
            pngcheck
            nodejs
            elmPackages.elm-format
          ] ++ pkgs.lib.optionals pkgs.stdenv.isLinux [ pkgs.chromium ];
          shellHook = ''
            export JXL_INCLUDE_PATH="${pkgs.libjxl.dev}/include"
            export JXL_LIB_PATH="${pkgs.libjxl}/lib"
            export BLAR_TEST_ZLIB="${pkgs.zlib}/lib/libz${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}"
          '';
        };

        packages.default = pkgs.stdenv.mkDerivation {
          inherit pname version;
          src = nativeSource;
          nativeBuildInputs = [ zig ]
            ++ pkgs.lib.optionals isDarwin [
              pkgs.darwin.cctools
              pkgs.apple-sdk
            ];
          buildInputs = [ pkgs.libjxl pkgs.zlib ];
          dontConfigure = true;
          dontInstall = true;
          dontFixup = true;
          buildPhase = ''
            export HOME="$TMPDIR"
            export ZIG_GLOBAL_CACHE_DIR=$TMPDIR/zig-cache
            mkdir -p $ZIG_GLOBAL_CACHE_DIR
            cp -r ${zigDeps}/* $ZIG_GLOBAL_CACHE_DIR/
            chmod -R u+w $ZIG_GLOBAL_CACHE_DIR
            zig build --prefix $out -Doptimize=ReleaseFast \
              -Djxl-include-path=${pkgs.libjxl.dev}/include \
              -Djxl-lib-path=${pkgs.libjxl}/lib \
              -Dzlib-include-path=${pkgs.zlib.dev}/include \
              -Dzlib-lib-path=${pkgs.zlib}/lib
            ${pkgs.lib.optionalString pkgs.stdenv.isLinux ''
              ${pkgs.patchelf}/bin/patchelf \
                --set-interpreter ${pkgs.stdenv.cc.bintools.dynamicLinker} \
                "$out/bin/blar"
            ''}
          '';
          doInstallCheck = true;
          installCheckPhase = ''
            bash tests/cli/package_test "$out"
          '';
        };

        checks.fixtures = pkgs.runCommand "blar-fixture-tests" {
          nativeBuildInputs = [ pkgs.luajit pkgs.unzip pkgs.pngcheck ];
          BLAR_TEST_ZLIB = "${pkgs.zlib}/lib/libz${pkgs.stdenv.hostPlatform.extensions.sharedLibrary}";
        } ''
          cp -r ${./tests} tests
          chmod -R u+w tests
          patchShebangs tests/helpers/fixtures tests/helpers/audit-report
          luajit tests/unit/fixtures_test.lua
          luajit tests/unit/audit_report_test.lua
          bash tests/cli/fixtures_test
          touch $out
        '';

        checks.default = pkgs.stdenv.mkDerivation {
          pname = "${pname}-tests";
          inherit version;
          src = nativeSource;
          nativeBuildInputs = [ zig ]
            ++ pkgs.lib.optionals isDarwin [
              pkgs.darwin.cctools
              pkgs.apple-sdk
            ];
          buildInputs = [ pkgs.libjxl pkgs.zlib ];
          dontConfigure = true;
          dontFixup = true;
          buildPhase = ''
            export HOME="$TMPDIR"
            export ZIG_GLOBAL_CACHE_DIR=$TMPDIR/zig-cache
            mkdir -p $ZIG_GLOBAL_CACHE_DIR
            cp -r ${zigDeps}/* $ZIG_GLOBAL_CACHE_DIR/
            chmod -R u+w $ZIG_GLOBAL_CACHE_DIR
            ${pkgs.lib.optionalString pkgs.stdenv.isLinux ''
              # On NixOS the binary's baked-in dynamic interpreter
              # (/lib64/ld-linux-x86-64.so.2) is missing from the build
              # sandbox. Test binaries link libjxl -> libc so they
              # cannot exec without the interpreter.
              #
              # We cannot pass -Ddynamic-linker to zig because the flag
              # propagates to compiler_rt's shared-library variant
              # which then errors with LldCannotSpecifyDynamicLinker-
              # ForSharedLibraries. Instead: install-tests to emit the
              # test binary, patchelf it in place, then run it
              # directly bypassing `zig build test`.
              GLIBC_LD=$(echo ${pkgs.glibc.out}/lib/ld-linux-*.so.*)

              zig build install-tests \
                -Doptimize=ReleaseFast \
                -Djxl-include-path=${pkgs.libjxl.dev}/include \
                -Djxl-lib-path=${pkgs.libjxl}/lib \
                -Dzlib-include-path=${pkgs.zlib.dev}/include \
                -Dzlib-lib-path=${pkgs.zlib}/lib

              ${pkgs.patchelf}/bin/patchelf --set-interpreter "$GLIBC_LD" \
                zig-out/tests/ffi_tests

              timeout 600 zig-out/tests/ffi_tests || { echo "Tests failed"; exit 1; }
            ''}
            ${pkgs.lib.optionalString pkgs.stdenv.isDarwin ''
              timeout 600 zig build test \
                -Djxl-include-path=${pkgs.libjxl.dev}/include \
                -Djxl-lib-path=${pkgs.libjxl}/lib \
                -Dzlib-include-path=${pkgs.zlib.dev}/include \
                -Dzlib-lib-path=${pkgs.zlib}/lib \
                || { echo "Tests failed"; exit 1; }
            ''}
          '';
          installPhase = ''
            mkdir -p $out
            echo "tests passed" > $out/result
          '';
        };
      }
    );
}
