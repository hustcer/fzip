# fzip Benchmark Report

- Platform: Darwin arm64
- MoonBit: moon 0.1.20261126 (ccd306a 2026-11-26)
- Target: native
- Date: 2026-12-03

> **Note**:
>
> - `Max-Min Ratio` is calculated as the slowest mean time divided by the fastest mean time within the same row. `1.0x` means a tie; larger values mean a wider performance spread.
> - `Compression Ratio` is calculated as compressed size divided by original size. Smaller is better.

## DEFLATE Compress

| Pattern | Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner   | Max-Min Ratio | fzip Ratio | moonzip Ratio | [zlib](https://github.com/mizchi/zlib.mbt) Ratio | [compress](https://github.com/bikallem/compress) Ratio |
| ------- | ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | -------- | ------------- | ---------- | ------------- | ------------------------------------------------ | ------------------------------------------------------ |
| zeros   | 1K   | 0.81 µs  | 31.42 µs  | 7.82 µs                                    | 8.32 µs                                          | fzip     | 38.8x         | 1.0%       | 1.0%          | 1.2%                                             | 1.4%                                                   |
| zeros   | 100K | 57.1 µs  | 300.17 µs | 284.23 µs                                  | 52.13 µs                                         | compress | 5.8x          | 0.1%       | 0.1%          | 0.4%                                             | 0.1%                                                   |
| seq     | 1K   | 1.53 µs  | 38.45 µs  | 184.04 µs                                  | 13.79 µs                                         | fzip     | 120.3x        | 27.2%      | 27.2%         | 27.4%                                            | 27.7%                                                  |
| seq     | 100K | 74.15 µs | 306.19 µs | 469.54 µs                                  | 118.38 µs                                        | fzip     | 6.3x          | 0.7%       | 0.7%          | 0.9%                                             | 0.7%                                                   |
| random  | 1K   | 29.15 µs | 90.85 µs  | 168.37 µs                                  | 27.23 µs                                         | compress | 6.2x          | 100.5% ⚠️  | 105.2% ⚠️     | 105.1% ⚠️                                        | 105.5% ⚠️                                              |
| random  | 100K | 2480 µs  | 28220 µs  | 2240 µs                                    | 1700 µs                                          | compress | 16.6x         | 100.0% ⚠️  | 100.1% ⚠️     | 100.1% ⚠️                                        | 100.2% ⚠️                                              |

> **⚠️ Note**:
>
> - `fzip` switches to store mode (level 0) upon detecting uncompressible data (e.g., random 100K), skipping LZ77 search, resulting in extremely high speed but no compression effect.

## DEFLATE Decompress

| Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner | Max-Min Ratio |
| ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | ------ | ------------- |
| 1K   | 1.05 µs  | 3.69 µs   | 11.82 µs                                   | 1.44 µs                                          | fzip   | 11.3x         |
| 100K | 12.76 µs | 228.56 µs | 71.77 µs                                   | 17.05 µs                                         | fzip   | 17.9x         |

> **Note**: Decompress benchmarks use self-produced streams: each library decompresses data produced by its own compressor for that format.

## GZIP

| Operation  | Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner      | Max-Min Ratio | fzip Ratio | moonzip Ratio | [zlib](https://github.com/mizchi/zlib.mbt) Ratio | [compress](https://github.com/bikallem/compress) Ratio |
| ---------- | ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | ----------- | ------------- | ---------- | ------------- | ------------------------------------------------ | ------------------------------------------------------ |
| compress   | 1K   | 2.1 µs   | 39.75 µs  | 1.2 µs                                     | 14.33 µs                                         | mizchi/zlib | 33.1x         | 29.0%      | 29.0%         | 102.2% ⚠️                                        | 29.5%                                                  |
| compress   | 100K | 128.6 µs | 568.97 µs | 115.65 µs                                  | 160.76 µs                                        | mizchi/zlib | 4.9x          | 0.7%       | 0.7%          | 100.0% ⚠️                                        | 0.7%                                                   |
| decompress | 1K   | 1.52 µs  | 6.54 µs   | 1.5 µs                                     | 2.08 µs                                          | mizchi/zlib | 4.4x          | -          | -             | -                                                | -                                                      |
| decompress | 100K | 65.43 µs | 494.81 µs | 130.78 µs                                  | 61.86 µs                                         | compress    | 8.0x          | -          | -             | -                                                | -                                                      |

> **Note**:
>
> - Decompress benchmarks use self-produced streams: each library decompresses data produced by its own compressor for that format.
> - `mizchi/zlib` `gzip_compress` only emits stored blocks (no real compression), so its 1K/100K compression ratios are ≈100%.

## Zlib

| Operation  | Size | fzip      | moonzip  | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner | Max-Min Ratio | fzip Ratio | moonzip Ratio | [zlib](https://github.com/mizchi/zlib.mbt) Ratio | [compress](https://github.com/bikallem/compress) Ratio |
| ---------- | ---- | --------- | -------- | ------------------------------------------ | ------------------------------------------------ | ------ | ------------- | ---------- | ------------- | ------------------------------------------------ | ------------------------------------------------------ |
| compress   | 1K   | 1.93 µs   | 36.96 µs | 184.37 µs                                  | 14.32 µs                                         | fzip   | 95.5x         | 27.8%      | 27.8%         | 28.0%                                            | 28.3%                                                  |
| compress   | 100K | 110.54 µs | 370.5 µs | 504.96 µs                                  | 155.49 µs                                        | fzip   | 4.6x          | 0.7%       | 0.7%          | 0.9%                                             | 0.7%                                                   |
| decompress | 1K   | 1.45 µs   | 4.29 µs  | 12.23 µs                                   | 1.95 µs                                          | fzip   | 8.4x          | -          | -             | -                                                | -                                                      |
| decompress | 100K | 50.09 µs  | 278.1 µs | 113.71 µs                                  | 56.12 µs                                         | fzip   | 5.6x          | -          | -             | -                                                | -                                                      |

> **Note**: Decompress benchmarks use self-produced streams: each library decompresses data produced by its own compressor for that format.

## ZIP

| Operation  | fzip     | moonzip   | Winner | Max-Min Ratio | fzip Ratio | moonzip Ratio |
| ---------- | -------- | --------- | ------ | ------------- | ---------- | ------------- |
| compress   | 54.25 µs | 280.59 µs | fzip   | 5.2x          | 73.7%      | 74.8%         |
| decompress | 1.48 µs  | 29.72 µs  | fzip   | 20.1x         | -          | -             |

> **Note**: `mizchi/zlib` and `bikallem/compress` do not provide ZIP APIs, so they are omitted from this table.

## Checksum

| Algorithm | Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner   | Max-Min Ratio |
| --------- | ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | -------- | ------------- |
| CRC32     | 1K   | 0.55 µs  | 2.59 µs   | 0.5 µs                                     | 0.45 µs                                          | compress | 5.8x          |
| CRC32     | 100K | 54.16 µs | 262.02 µs | 49.34 µs                                   | 44.38 µs                                         | compress | 5.9x          |
| ADLER32   | 1K   | 0.35 µs  | 0.51 µs   | 0.45 µs                                    | 0.38 µs                                          | fzip     | 1.5x          |
| ADLER32   | 100K | 34.49 µs | 47.45 µs  | 41.6 µs                                    | 38.54 µs                                         | fzip     | 1.4x          |

## Auto-detect Decompress

| Size | fzip     | moonzip   | Winner | Max-Min Ratio |
| ---- | -------- | --------- | ------ | ------------- |
| 1K   | 1.52 µs  | 6.54 µs   | fzip   | 4.3x          |
| 100K | 61.91 µs | 492.25 µs | fzip   | 8.0x          |
