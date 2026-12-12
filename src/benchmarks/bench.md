# fzip Benchmark Report

- Platform: Darwin arm64
- MoonBit: moon 0.1.20261207 (454d7df 2026-12-07)
- Target: native
- Date: 2026-12-12

> **Note**:
>
> - `Max-Min Ratio` is calculated as the slowest mean time divided by the fastest mean time within the same row. `1.0x` means a tie; larger values mean a wider performance spread.
> - `Compression Ratio` is calculated as compressed size divided by original size. Smaller is better.

## DEFLATE Compress

| Pattern | Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner   | Max-Min Ratio | fzip Ratio | moonzip Ratio | [zlib](https://github.com/mizchi/zlib.mbt) Ratio | [compress](https://github.com/bikallem/compress) Ratio |
| ------- | ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | -------- | ------------- | ---------- | ------------- | ------------------------------------------------ | ------------------------------------------------------ |
| zeros   | 1K   | 0.63 µs  | 27.81 µs  | 7.53 µs                                    | 8.18 µs                                          | fzip     | 44.1x         | 1.0%       | 1.0%          | 1.2%                                             | 1.4%                                                   |
| zeros   | 100K | 39.07 µs | 295.24 µs | 282.58 µs                                  | 51.75 µs                                         | fzip     | 7.6x          | 0.1%       | 0.1%          | 0.4%                                             | 0.1%                                                   |
| seq     | 1K   | 1.38 µs  | 29.04 µs  | 182.34 µs                                  | 13.76 µs                                         | fzip     | 132.1x        | 27.2%      | 27.2%         | 27.4%                                            | 27.7%                                                  |
| seq     | 100K | 51.02 µs | 300.68 µs | 471.87 µs                                  | 117.21 µs                                        | fzip     | 9.2x          | 0.7%       | 0.7%          | 0.9%                                             | 0.7%                                                   |
| random  | 1K   | 29.23 µs | 86.18 µs  | 168.12 µs                                  | 27.87 µs                                         | compress | 6.0x          | 100.5% ⚠️  | 105.2% ⚠️     | 105.1% ⚠️                                        | 105.5% ⚠️                                              |
| random  | 100K | 2520 µs  | 27800 µs  | 2220 µs                                    | 1710 µs                                          | compress | 16.3x         | 100.0% ⚠️  | 100.1% ⚠️     | 100.1% ⚠️                                        | 100.2% ⚠️                                              |

> **⚠️ Note**:
>
> - `fzip` switches to store mode (level 0) upon detecting uncompressible data (e.g., random 100K), skipping LZ77 search, resulting in extremely high speed but no compression effect.

## DEFLATE Decompress

| Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner | Max-Min Ratio |
| ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | ------ | ------------- |
| 1K   | 1.03 µs  | 3.57 µs   | 11.66 µs                                   | 1.4 µs                                           | fzip   | 11.3x         |
| 100K | 11.89 µs | 232.48 µs | 73.35 µs                                   | 17.19 µs                                         | fzip   | 19.6x         |

> **Note**: Decompress benchmarks use self-produced streams: each library decompresses data produced by its own compressor for that format.

## GZIP

| Operation  | Size | fzip      | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner      | Max-Min Ratio | fzip Ratio | moonzip Ratio | [zlib](https://github.com/mizchi/zlib.mbt) Ratio | [compress](https://github.com/bikallem/compress) Ratio |
| ---------- | ---- | --------- | --------- | ------------------------------------------ | ------------------------------------------------ | ----------- | ------------- | ---------- | ------------- | ------------------------------------------------ | ------------------------------------------------------ |
| compress   | 1K   | 1.94 µs   | 36.08 µs  | 1.23 µs                                    | 14.58 µs                                         | mizchi/zlib | 29.3x         | 29.0%      | 29.0%         | 102.2% ⚠️                                        | 29.5%                                                  |
| compress   | 100K | 107.25 µs | 558.74 µs | 114.91 µs                                  | 160.99 µs                                        | fzip        | 5.2x          | 0.7%       | 0.7%          | 100.0% ⚠️                                        | 0.7%                                                   |
| decompress | 1K   | 1.52 µs   | 6.47 µs   | 1.51 µs                                    | 2.08 µs                                          | mizchi/zlib | 4.3x          | -          | -             | -                                                | -                                                      |
| decompress | 100K | 66.29 µs  | 483.94 µs | 132.33 µs                                  | 63.24 µs                                         | compress    | 7.7x          | -          | -             | -                                                | -                                                      |

> **Note**:
>
> - Decompress benchmarks use self-produced streams: each library decompresses data produced by its own compressor for that format.
> - `mizchi/zlib` `gzip_compress` only emits stored blocks (no real compression), so its 1K/100K compression ratios are ≈100%.

## Zlib

| Operation  | Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner | Max-Min Ratio | fzip Ratio | moonzip Ratio | [zlib](https://github.com/mizchi/zlib.mbt) Ratio | [compress](https://github.com/bikallem/compress) Ratio |
| ---------- | ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | ------ | ------------- | ---------- | ------------- | ------------------------------------------------ | ------------------------------------------------------ |
| compress   | 1K   | 1.67 µs  | 31.36 µs  | 182.84 µs                                  | 14.2 µs                                          | fzip   | 109.5x        | 27.8%      | 27.8%         | 28.0%                                            | 28.3%                                                  |
| compress   | 100K | 78.92 µs | 346.75 µs | 517.7 µs                                   | 156.94 µs                                        | fzip   | 6.6x          | 0.7%       | 0.7%          | 0.9%                                             | 0.7%                                                   |
| decompress | 1K   | 1.32 µs  | 4.21 µs   | 12.61 µs                                   | 1.89 µs                                          | fzip   | 9.6x          | -          | -             | -                                                | -                                                      |
| decompress | 100K | 39.73 µs | 274.8 µs  | 114.07 µs                                  | 54.83 µs                                         | fzip   | 6.9x          | -          | -             | -                                                | -                                                      |

> **Note**: Decompress benchmarks use self-produced streams: each library decompresses data produced by its own compressor for that format.

## ZIP

| Operation  | fzip     | moonzip   | Winner | Max-Min Ratio | fzip Ratio | moonzip Ratio |
| ---------- | -------- | --------- | ------ | ------------- | ---------- | ------------- |
| compress   | 54.57 µs | 247.02 µs | fzip   | 4.5x          | 73.7%      | 74.8%         |
| decompress | 1.52 µs  | 31.49 µs  | fzip   | 20.7x         | -          | -             |

> **Note**: `mizchi/zlib` and `bikallem/compress` do not provide ZIP APIs, so they are omitted from this table.

## Checksum

| Algorithm | Size | fzip     | moonzip   | [zlib](https://github.com/mizchi/zlib.mbt) | [compress](https://github.com/bikallem/compress) | Winner   | Max-Min Ratio |
| --------- | ---- | -------- | --------- | ------------------------------------------ | ------------------------------------------------ | -------- | ------------- |
| CRC32     | 1K   | 0.57 µs  | 2.57 µs   | 0.5 µs                                     | 0.46 µs                                          | compress | 5.6x          |
| CRC32     | 100K | 56.84 µs | 256.31 µs | 48.75 µs                                   | 43.71 µs                                         | compress | 5.9x          |
| ADLER32   | 1K   | 0.29 µs  | 0.51 µs   | 0.45 µs                                    | 0.38 µs                                          | fzip     | 1.8x          |
| ADLER32   | 100K | 27.06 µs | 47.25 µs  | 41.53 µs                                   | 38.96 µs                                         | fzip     | 1.7x          |

## Auto-detect Decompress

| Size | fzip     | moonzip   | Winner | Max-Min Ratio |
| ---- | -------- | --------- | ------ | ------------- |
| 1K   | 1.59 µs  | 6.4 µs    | fzip   | 4.0x          |
| 100K | 67.25 µs | 485.87 µs | fzip   | 7.2x          |
