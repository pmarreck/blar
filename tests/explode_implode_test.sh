#!/usr/bin/env bash
set -u

PROJECT_DIR=$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)
BLAR="${BLAR:-$PROJECT_DIR/zig-out/bin/blar}"
TMPDIR_TEST=$(mktemp -d)
trap 'rm -rf "$TMPDIR_TEST"' EXIT

# Create test files
mkdir -p "$TMPDIR_TEST/src"
echo "hello world" > "$TMPDIR_TEST/src/hello.txt"
mkdir -p "$TMPDIR_TEST/src/subdir"
echo "nested" > "$TMPDIR_TEST/src/subdir/nested.txt"

# Create archive from relative paths by cd'ing into src
(cd "$TMPDIR_TEST/src" && "$BLAR" create -o "$TMPDIR_TEST/test.blar" hello.txt subdir)

# Explode to directory tree
"$BLAR" explode "$TMPDIR_TEST/test.blar" -C "$TMPDIR_TEST/tree"

# Should have files
test -f "$TMPDIR_TEST/tree/hello.txt" || { echo "FAIL: hello.txt missing"; exit 1; }
test -f "$TMPDIR_TEST/tree/subdir/nested.txt" || { echo "FAIL: nested.txt missing"; exit 1; }

# File content should match
diff <(echo "hello world") "$TMPDIR_TEST/tree/hello.txt" || { echo "FAIL: hello.txt content"; exit 1; }
diff <(echo "nested") "$TMPDIR_TEST/tree/subdir/nested.txt" || { echo "FAIL: nested.txt content"; exit 1; }

# Should have metadata sidecar
test -f "$TMPDIR_TEST/tree/__meta__.json" || { echo "FAIL: __meta__.json missing"; exit 1; }

# Metadata should be valid JSON-ish (has opening brace)
head -c 1 "$TMPDIR_TEST/tree/__meta__.json" | grep -q '{' || { echo "FAIL: __meta__.json not JSON"; exit 1; }

echo "PASS: blar explode basic"

# Test compressed archive
(cd "$TMPDIR_TEST/src" && "$BLAR" create -z -o "$TMPDIR_TEST/test_z.blar" hello.txt)
"$BLAR" explode "$TMPDIR_TEST/test_z.blar" -C "$TMPDIR_TEST/tree_z"
test -f "$TMPDIR_TEST/tree_z/hello.txt" || { echo "FAIL: compressed explode"; exit 1; }

echo "PASS: blar explode compressed"

# Test that subdirectory has its own __meta__.json
test -f "$TMPDIR_TEST/tree/subdir/__meta__.json" || { echo "FAIL: subdir __meta__.json missing"; exit 1; }
head -c 1 "$TMPDIR_TEST/tree/subdir/__meta__.json" | grep -q '{' || { echo "FAIL: subdir __meta__.json not JSON"; exit 1; }

echo "PASS: blar explode nested metadata"

# Test mode is preserved in metadata JSON
grep -q '"mode"' "$TMPDIR_TEST/tree/__meta__.json" || { echo "FAIL: mode not in __meta__.json"; exit 1; }
grep -q '"mtime"' "$TMPDIR_TEST/tree/__meta__.json" || { echo "FAIL: mtime not in __meta__.json"; exit 1; }

echo "PASS: blar explode metadata fields"

# === Round-trip test: implode back to archive ===
"$BLAR" implode "$TMPDIR_TEST/tree" -o "$TMPDIR_TEST/roundtrip.blar"

# Extract both and compare
mkdir -p "$TMPDIR_TEST/orig_extract" "$TMPDIR_TEST/rt_extract"
"$BLAR" extract "$TMPDIR_TEST/test.blar" -C "$TMPDIR_TEST/orig_extract"
"$BLAR" extract "$TMPDIR_TEST/roundtrip.blar" -C "$TMPDIR_TEST/rt_extract"

diff "$TMPDIR_TEST/orig_extract/hello.txt" "$TMPDIR_TEST/rt_extract/hello.txt" || { echo "FAIL: hello.txt differs"; exit 1; }
diff "$TMPDIR_TEST/orig_extract/subdir/nested.txt" "$TMPDIR_TEST/rt_extract/subdir/nested.txt" || { echo "FAIL: nested.txt differs"; exit 1; }

echo "PASS: explode/implode round-trip"

# === Compressed output test ===
"$BLAR" implode "$TMPDIR_TEST/tree" -o "$TMPDIR_TEST/rt_z.blar" -z
mkdir -p "$TMPDIR_TEST/rt_z_extract"
"$BLAR" extract "$TMPDIR_TEST/rt_z.blar" -C "$TMPDIR_TEST/rt_z_extract"
diff "$TMPDIR_TEST/orig_extract/hello.txt" "$TMPDIR_TEST/rt_z_extract/hello.txt" || { echo "FAIL: compressed implode"; exit 1; }

echo "PASS: compressed implode"

# === Verify imploded archive integrity ===
"$BLAR" verify "$TMPDIR_TEST/roundtrip.blar" || { echo "FAIL: roundtrip archive verification"; exit 1; }

echo "PASS: imploded archive verifies"

# === Verify directory entries are preserved ===
"$BLAR" list "$TMPDIR_TEST/roundtrip.blar" | grep -q "subdir" || { echo "FAIL: subdir not in imploded archive"; exit 1; }

echo "PASS: directory entries preserved in implode"

echo ""
echo "Results: 8 passed, 0 failed"
