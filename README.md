# blar

[![Mechatron Prime CI](https://img.shields.io/endpoint?url=https%3A%2F%2Fthelio-nixos.tail66c90.ts.net%2Fbadges%2Fblar.json&style=for-the-badge)](https://thelio-nixos.tail66c90.ts.net/mechatron-prime/)

<!-- guide -->
Pack a directory, verify its contents and read one file without extracting the tree. **blar** can open compressed formats such as PNG and ZIP, recompress their contents and rebuild the original format on extraction. Use the CLI, C API or macOS app. Here’s how to inspect the first entry and read its contents with the CLI.

```console
$ printf 'porch light on\n' > note.txt
$ blar create -o trip.blar note.txt
Created trip.blar (301 B)
$ blar peek trip.blar '[1][0]' --type
FILE
$ blar cat trip.blar note.txt
porch light on
```

This sample started with `82 2D 01`. The first byte says two length bytes follow. Read the low byte first and you get 45 + 256 = 301 bytes, including the length itself. Metadata can change the size of your archive.
<!-- guide -->

[**Try the interactive guide**](https://pmarreck.github.io/blar/README.html) · Edit a 64-bit length, inspect each BLIP byte, or run `blar peek` on a sample file you can change in your browser.

## Build and try it

With [Nix](https://nixos.org/) and flakes enabled, run these commands from the checkout. The flake pins Zig 0.16.0.

```bash
nix build
export PATH="$PWD/result/bin:$PATH"
# Run the example above, then check and extract the archive.
blar verify trip.blar
blar list trip.blar
blar extract trip.blar -C restored/
```

<!-- guide -->
## When you need the original bytes

Rebuilding a DEFLATE stream can change the file even when its contents match. In the [reconstruction tests](./docs/plan_context/2026-10-14-reconstruction-baseline.md), all three expanded ZIPs kept every member name and payload but changed archive bytes. Two expanded PNGs kept the same pixels but changed bytes. This also matters for Office documents and some PDFs.

For exact preservation, keep files intact inside the archive and compare them after extraction. `verify` checks archive integrity. Only a comparison with the originals establishes byte identity.

```bash
blar create -z --no-expand-containers -o originals.blar report.docx
blar verify originals.blar
blar extract originals.blar -C restored/
cmp report.docx restored/report.docx
```
<!-- guide -->

## Work with an archive

```bash
blar create -z -o project.blar project/         # compress a directory
blar create -z -e -o private.blar project/      # add encryption
blar info project.blar --json                   # inspect metadata
blar peek trip.blar '[1][0][0][pa]'            # read the first path
blar poke trip.blar '[1][0][1]' --value 'off' -o edited.blar
blar to-json trip.blar | blar from-json -o rebuilt.blar
blar create --segment-size 100M -o parts.blar project/
```

The [command reference](./docs/commands.md) covers shortcuts, segments, path expressions and encryption. Archive JSON v1 stores binary fields as printable-binary strings. It has its own schema, distinct from the general `.pb.json` profile. Exported JSON can contain plaintext from encrypted archives.

## Develop

- `./test` runs the packaged CLI, Zig tests, LuaJIT fixtures, archive round trips, Elm tests and review, and guide checks. `./bm` runs benchmarks.
- `nix build .#guide --out-link result-guide` builds a self-contained guide. Open `result-guide/README.html` locally.
- The [C interface](./src/blar.h) exposes archive operations. Zig consumers can set `-Denable_image=false` to omit libjxl. PNG and ZIP still require zlib.
- The [BLAR specification](./BLAR_ARCHIVE_SPEC.md) defines the archive. [BLIP](https://github.com/pmarreck/BLIP) defines lengths and containers. [mini_blar](https://github.com/pmarreck/mini_blar) implements a smaller subset.

[Intent](./INTENT.md) · [Terminology](./TERMINOLOGY.md) · [Code map](./CODE_MINIMAP.md) · [Plan](./PLAN.md) · [MIT license](./LICENSE)
