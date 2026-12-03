## MSPA 2.4.4 standalone builds (optimized C)

Prebuilt binaries for five platforms plus a Linux x86_64 compatibility build.
No Python, GDAL, PROJ or mial4mspa installation is required on the target
machine. The MSPA engine remains **version 2.4**.

This release renames the amended source snapshot from `mial-master` to
`mial4mspa` and updates all build paths, the static library name and the
documentation. The binary behaviour is unchanged.

The C output still carries the GTB-style `ImageDescription` and `Software`
tags. When the input is a GeoTIFF, the standard GeoTIFF georeferencing tags,
resolution and resolution unit are copied to the output; a plain TIFF input
still produces a plain TIFF with the GTB metadata.

It also contains the optimized C implementation. The algorithm and every
output class are unchanged: the result is pixel-identical to the archived
baseline (`c-baseline-v2.4`), including a 214,000×152,000 Turkey map.

Measured on that map with 150 OpenMP threads:

| | Original C | Optimized C |
|---|---:|---:|
| Wall time | 11,935.71 s (3 h 18 min 56 s) | 10,715.17 s (2 h 58 min 35 s) |
| Peak RSS | 763,001,468 KB (727.7 GiB) | 572,375,664 KB (545.9 GiB) |
| Peak-RAM factor | 24.0× uncompressed | **18.0×** uncompressed |

The optimized build used **10.2% less wall-clock time** (1.11× faster, about
20 minutes saved) and **25.0% less peak RAM** (1.33× lower, about 182 GiB
saved), with identical per-pixel output.

| Platform | File |
|---|---|
| Linux x86_64 | `mspa-2.4.4-linux-x86_64.tar.gz` |
| Linux x86_64 (older glibc) | `mspa-2.4.4-linux-x86_64-glibc2.31.tar.gz` |
| Linux aarch64 | `mspa-2.4.4-linux-aarch64.tar.gz` |
| macOS Apple Silicon | `mspa-2.4.4-macos-arm64.tar.gz` |
| Windows x86_64 | `mspa-2.4.4-windows-x86_64.zip` |
| Windows ARM64 | `mspa-2.4.4-windows-arm64.zip` |

The default Linux x86_64 and aarch64 binaries are built on Ubuntu 22.04 and
require **GLIBC 2.34 or newer** (tested with the distribution GLIBC 2.35).
The extra `...-glibc2.31.tar.gz` archive is built on Debian 11 and requires
**GLIBC 2.31 or newer**. All variants produce identical MSPA output.

The macOS archive contains a single self-contained executable. The binary
is ad-hoc signed and not notarised. After extracting, clear the quarantine
and run it:

```sh
cd mspa-2.4.4-macos-arm64
xattr -cr .
```

Only a Developer ID signature plus Apple notarisation avoids the warning
entirely.

The Windows binaries are unsigned; SmartScreen may show a warning.

Verify the downloads with the attached `SHA256SUMS` file.

### Also available

- Original C implementation: tag [`c-baseline-v2.4`](https://github.com/vogtpet/MSPAstandalone/tree/c-baseline-v2.4) (see `source/ARCHIVE.md`).
- Previous release: [`v2.4.1`](https://github.com/vogtpet/MSPAstandalone/releases/tag/v2.4.1).
- Pure-Python alternative: [`python/`](https://github.com/vogtpet/MSPAstandalone/tree/main/python).

### Citation

If you use MSPA in a publication, please cite:

- P. Soille and P. Vogt (2009): *Morphological segmentation of binary
  patterns*. Pattern Recognition Letters 30(4):456–459.
  https://doi.org/10.1016/j.patrec.2008.10.015
- P. Soille and P. Vogt (2022): *Morphological Spatial Pattern Analysis:
  open source release*. ISPRS Archives XLVIII-4/W1-2022, 427–433.
  https://doi.org/10.5194/isprs-archives-XLVIII-4/W1-2022-427-2022
