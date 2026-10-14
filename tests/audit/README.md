# Reconstruction fidelity checks

Byte identity and decoded-content identity are separate measurements. A hash
mismatch establishes different bytes; it cannot establish preserved content.
The corpus audit reports byte identity only. The bounded regression matrix
also checks PNG pixels and ZIP member contents through independent readers.

## Required bounded baseline

`./test` runs `tests/cli/reconstruction_test` by default. It generates PNG, ZIP,
and FlateDecode PDF samples with zlib levels 1, 6, and 9, plus one JPEG-bearing
PDF. Each sample is archived and extracted with expansion enabled and disabled.
All fixtures are generated locally with LuaJIT; no downloaded or private corpus
is required.

Archive metadata must confirm the expected representation. FlateDecode-only
PDFs currently remain opaque even when expansion is requested, so their byte
identity is not evidence of exact DEFLATE reconstruction.

- `cmp` establishes byte identity, and opaque storage must preserve exact bytes.
- `pngcheck` validates reconstructed PNGs; the test PNG reader compares image
  shape and decoded pixels. This does not verify arbitrary ancillary metadata.
- `unzip` validates reconstructed ZIPs and checks the full member-name set and
  every fixture member's bytes. This does not claim preservation of every ZIP
  metadata field or compressed representation.
- The PDF samples must match byte for byte. The matrix has no general PDF
  semantic comparator; a changed PDF fails instead of being labeled content-only.

The matrix prints one tab-separated measurement per sample and storage mode,
followed by a pass/fail count. It tests a small synthetic set, not universal
reconstruction guarantees. See [the measured baseline](../../docs/plan_context/2026-10-14-reconstruction-baseline.md)
for results and limitations.

## Extended corpus audit

From the repository root:

```bash
nix develop -c bash tests/audit/scripts/run_audit.sh --corpus public --no-difz
nix develop -c bash tests/audit/scripts/run_audit.sh --corpus local --no-difz
nix develop -c bash tests/audit/scripts/run_audit.sh --format pdf --no-difz
```

The corpus audit is a manual investigation, separate from the required bounded
matrix. It does not currently run as a full-corpus CI gate. Omit `--no-difz` to
measure residual patch sizes when a compatible `difz` executable is available.
A small patch does not establish decoded-content identity.

`results/audit-YYYY-MM-DD.csv` records format, generator, relative path, original
and archive sizes, byte identity or create/extract failure, optional residual
patch size and ratio, and elapsed milliseconds. The accompanying Markdown file
summarizes those records. JSON output is not implemented.

## Corpora

`corpus_public/<format>/<generator>/` holds tracked synthetic and public samples.
`corpus_public/SOURCES.md` records their provenance. The generator scripts use
external tools such as ImageMagick and document converters when available;
missing generators are reported in `results/synthetic-skipped.log`. Such skips
are incomplete corpus coverage, not successful reconstruction checks.

`corpus_local/<format>/wild/` is ignored local storage for explicitly selected
private samples. Configure `scripts/sample_local.sh --nas-root <local-source>`
when that collection is authorized. Private samples and results must remain
untracked. Review provenance, licensing, and privacy before promoting any local
sample into the public corpus.
