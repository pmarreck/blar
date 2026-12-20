# blar command reference

See the [quick start](../README.md) for installation and limits on exact reconstruction.

### Smart defaults (no subcommand needed)

```bash
blar myproject/              # create archive (detects directory)
blar archive.blar            # extract (detects .blar extension)
blar -z myproject/           # create with compression
```

### Explicit commands

```bash
blar create -o archive.blar myproject/        # archive a directory tree
blar create myproject                         # default output: myproject.blar
blar create -o archive.blar file1 file2       # archive individual files
blar list archive.blar                        # list entries
blar extract archive.blar -C output_dir/      # extract restoring perms+structure
blar verify archive.blar                      # BLAKE3-128 outer + per-file + Merkle
blar info archive.blar                        # metadata (counts, sizes)
blar cat archive.blar path/to/file.txt        # print single file to stdout
blar peek archive.blar "[1][0]" --type        # navigate structure
blar poke archive.blar "[1][0][1]" --value x  # modify a leaf value
blar to-json archive.blar | jq '.entries[].path'
blar from-json -o b.blar < input.json
```

### Tar-style shortcuts (hyphen optional)

```bash
blar cf archive.blar myproject/   # create
blar tf archive.blar              # list
blar xf archive.blar              # extract
blar Vf archive.blar              # verify
blar If archive.blar              # info
blar pf archive.blar file.txt     # cat (print)
blar kf archive.blar "[1][0]"     # peek
blar Kf archive.blar "[1][0][1]"  # poke
blar jf archive.blar              # to-json
blar Jf input.json -o out.blar    # from-json
```

### Segmentation

```bash
blar create --segment-size 100M -o archive.blar myproject/   # split during create
blar create --segment-count 4   -o archive.blar myproject/   # equal-sized N segments
blar split archive.blar --size 100M                          # split existing archive
blar join  archive.blar.000 archive.blar.001 ...             # rejoin segments
blar reassemble archive.blar.000                             # autodetect tail
```

`list`, `extract`, `verify`, `info` all auto-detect segment files.

## Inspecting archives (`peek`)

Navigate the binary structure with jq-like path expressions. Every container, metadata key, and hash is addressable.

```bash
blar peek archive.blar "[1][0]" --type            # FILE
blar peek archive.blar "[1][0].count"             # 2
blar peek archive.blar "[1][0].hash"              # a1b2c3d4e5f6a7b8
blar peek archive.blar "[1][0][0][pa]"            # file path
blar peek archive.blar "[1][0][0][md]"            # 0644 (mode as octal)
blar peek archive.blar "[1][0][0][mt]"            # 2026-02-24T10:30:00.123456789Z
blar peek archive.blar "[1][0][1]" --raw          # raw file content
blar peek archive.blar "[1][0][1]" --hex          # 0x68656c6c6f...
blar peek archive.blar ".hash"                    # archive's stored checksum
```

Archive structure: `ARRAY[DATA(magic), ARRAY[FILE[DICT{metadata}, DATA{content}], ...]]`.

`--raw` writes raw bytes (printable-binary-encoded with stderr warning if stdout is a tty). `--hex` shows payload hex for leaves and container checksum for aggregates. `--json` emits JSON with printable-binary identity check on strings. `--type` is shorthand for `.type`.

## Modifying archives (`poke`)

Same path syntax as `peek`, but *sets* values. The entire archive is re-serialized with all hashes, offsets, and index tables recomputed automatically.

```bash
blar poke archive.blar "[1][0][0][pa]" --value "renamed.txt"   # rename
blar poke archive.blar "[1][0][1]" -i data.bin                 # read from file
blar poke archive.blar "[1][0][1]" --value "x" -o modified.blar   # write to new file
blar poke archive.blar "[1][0][1]" --value "x" --backup           # .bak before overwrite
```

## JSON interchange

Use `to-json` to inspect files or edit metadata. Rebuilding recalculates
hashes, offsets and indexes. Choose compression and encryption again when
you import. For example, to rename a file in a new archive, run

```bash
blar to-json trip.blar | jq '(.entries[] | select(.path=="note.txt")).path = "log.txt"' | blar from-json -o renamed.blar
```

## Encryption

Encryption runs after compression and before checksumming.
The CLI reads the password from `BLIP_PASSWORD` or prompts for it.

```bash
blar create -e -o secret.blar myproject/                 # AES-256-GCM + Argon2id
blar create -e chacha -o secret.blar myproject/          # ChaCha20-Poly1305
blar create -e --kdf pbkdf2 -o secret.blar myproject/    # PBKDF2 instead
blar create -z -e -o secret.blar myproject/              # compress + encrypt
blar list secret.blar                                    # interactive prompt on stderr
```
