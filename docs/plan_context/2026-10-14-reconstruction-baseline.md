# Bounded reconstruction baseline

This baseline distinguishes original bytes from decoded content for ten
synthetic samples. `tests/cli/reconstruction_test` is part of `./test` and
runs each sample through expanded and opaque archive storage.

The test checks archive metadata to confirm PNG, ZIP, and JPEG-bearing PDF
expansion. FlateDecode-only PDFs are currently stored opaque even when expansion
is requested; byte identity for those samples does not prove DEFLATE rebuilding.

The fixtures include PNG, ZIP, and FlateDecode PDF at zlib levels 1, 6, and 9,
plus one PDF containing a JPEG. Fixture data, ZIP timestamps, and PDF object
serialization are deterministic. The data comes from the test fixture helpers,
not private documents or downloaded samples.

## Evidence boundaries

Direct `cmp` compares original and reconstructed bytes. Opaque storage must
preserve exact bytes. `pngcheck` checks reconstructed PNG validity, followed by
pixel and image-shape comparison through the independent test decoder. `unzip`
checks ZIP integrity, the complete member-name set, and every member's bytes.
The PDF samples must match exactly; a differing PDF is not assumed semantically
equivalent.

PNG checks do not establish preservation of all ancillary metadata. ZIP checks
do not establish preservation of all container metadata. The PDF set contains
simple synthetic files and cannot establish guarantees for arbitrary producer
encodings, signatures, incremental updates, or encrypted documents. Archive
checksums validate the stored representation and do not by themselves prove
forensic identity with the original input.

The matrix does not isolate whether each ZIP byte difference comes from
compressed representation, container metadata, or both.

## Results

Measured on 2026-10-14 on Linux x86-64, with the project's Zig 0.16 toolchain.
The archiver sources are unchanged from `61d6998`; this milestone changes the
fixtures, checks, reporting, and documentation. All 20 sample/mode cases passed.

| Input | Expansion-requested representation | Original bytes preserved | Content evidence |
|---|---|---|---|
| PNG, zlib 1 | PNG container | No | Decoded pixels and dimensions match |
| PNG, zlib 6 | PNG container | Yes | Decoded pixels and dimensions match |
| PNG, zlib 9 | PNG container | No | Decoded pixels and dimensions match |
| ZIP, zlib 1, 6, 9 | ZIP container | No, for all three | Member-name set and all member bytes match |
| FlateDecode PDF, zlib 1, 6, 9 | Opaque file | Yes, for all three | Exact bytes; no DEFLATE reconstruction exercised |
| JPEG-bearing PDF | PDF container | Yes | Exact bytes after JPEG reconstruction |

Opaque storage preserved all ten inputs byte for byte. Among the seven inputs
that actually expanded, two preserved exact bytes and five preserved the
decoded content checked here. These fractions describe this selected synthetic
set and must not be presented as estimated rates for real-world files.

The corpus report now labels byte mismatches as “decoded content not checked.”
The bounded matrix supplies separate content evidence for its PNG and ZIP
samples. The wider corpus audit and runtime DEFLATE warnings remain separate
work.

The complete `./test` run passed 744 checks on this Linux host under the shared
build-budget wrapper, including the restored directory/metadata and
explode/implode suites. The macOS-only xattr check was explicitly skipped;
this run supplies no native macOS or Windows validation.
