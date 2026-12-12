///|
/// Options for raw DEFLATE compression.
///
/// `level` follows the usual 0-9 compression scale: `0` stores data without
/// compression and higher values spend more CPU to improve compression ratio.
/// `mem` controls the internal hash table size; leave it as `0` to let fzip
/// choose a size from the input length. `dictionary` can be used when both the
/// compressor and decompressor share the same preset dictionary.
#derive(Debug)
pub(all) struct DeflateOptions {
  /// Compression level, from 0 (store) to 9 (maximum compression).
  level : Int32
  /// Memory level hint, expected to be 0-12. Use 0 to let fzip choose automatically.
  mem : Int32
  /// Optional preset dictionary for repeated or domain-specific data.
  dictionary : FixedArray[Byte]?
}

///|
pub extend DeflateOptions with Debug::{to_repr}

///|
/// Return the default raw DEFLATE compression options.
pub fn DeflateOptions::default() -> DeflateOptions {
  { level: 6, mem: 0, dictionary: None, }
}

///|
/// Options for raw DEFLATE decompression.
///
/// `out` lets callers provide a reusable output buffer. The buffer must be large
/// enough for the full uncompressed payload when it is supplied. The size limits
/// are enforced before or during decompression to protect callers from malformed
/// streams and zip-bomb style inputs.
#derive(Debug)
pub(all) struct InflateOptions {
  /// Optional pre-allocated output buffer; when supplied, it must fit the full output.
  out : FixedArray[Byte]?
  /// Optional preset dictionary used by the compressed stream.
  dictionary : FixedArray[Byte]?
  /// Maximum allowed uncompressed output size.
  max_output_size : Int32
  /// Maximum allowed compressed input size.
  max_input_size : Int32
}

///|
pub extend InflateOptions with Debug::{to_repr}

///|
/// Return the default raw DEFLATE decompression options.
pub fn InflateOptions::default() -> InflateOptions {
  {
    out: None,
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
  }
}

///|
/// Options for GZIP compression.
///
/// These options control the inner DEFLATE stream plus GZIP metadata. `mtime`
/// is a Unix timestamp in seconds; use `0` to leave the timestamp unset.
/// `filename` is written into the optional GZIP original-name field as
/// single-byte header data when it is non-empty. GZIP does not record a
/// dictionary identifier, so decompression must be given the same dictionary
/// out of band when one is used.
#derive(Debug)
pub(all) struct GzipOptions {
  /// Compression level, from 0 (store) to 9 (maximum compression).
  level : Int32
  /// Memory level hint, expected to be 0-12. Use 0 to let fzip choose automatically.
  mem : Int32
  /// Optional preset dictionary for the inner DEFLATE stream.
  dictionary : FixedArray[Byte]?
  /// Unix timestamp in seconds, or 0 to omit it from the header.
  mtime : Int32
  /// Optional original filename to store in the GZIP header as single-byte data.
  filename : String
}

///|
pub extend GzipOptions with Debug::{to_repr}

///|
/// Return the default GZIP compression options.
pub fn GzipOptions::default() -> GzipOptions {
  { level: 6, mem: 0, dictionary: None, mtime: 0, filename: "", }
}

///|
/// Options for GZIP decompression.
///
/// By default fzip verifies the CRC-32 footer to detect corrupted data. Disable
/// `verify_checksum` only when data integrity is already guaranteed elsewhere
/// and decompression speed is more important. Concatenated members are decoded
/// in order, with `max_output_size` applied to their combined output.
#derive(Debug)
pub(all) struct GunzipOptions {
  /// Optional pre-allocated output buffer; when supplied, it must fit the full output.
  out : FixedArray[Byte]?
  /// Optional preset dictionary used by the inner DEFLATE stream.
  dictionary : FixedArray[Byte]?
  /// Maximum allowed uncompressed output size.
  max_output_size : Int32
  /// Maximum allowed size of the complete compressed GZIP stream.
  max_input_size : Int32
  /// Whether to verify the GZIP CRC-32 checksum.
  verify_checksum : Bool
}

///|
pub extend GunzipOptions with Debug::{to_repr}

///|
/// Return the default GZIP decompression options.
pub fn GunzipOptions::default() -> GunzipOptions {
  {
    out: None,
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
    verify_checksum: true,
  }
}

///|
/// Options for Zlib compression.
///
/// Zlib wraps a raw DEFLATE stream with a header and Adler-32 checksum. When a
/// dictionary is supplied, its Adler-32 value is written to the Zlib header and
/// decompression must use the same dictionary.
#derive(Debug)
pub(all) struct ZlibOptions {
  /// Compression level, from 0 (store) to 9 (maximum compression).
  level : Int32
  /// Memory level hint, expected to be 0-12. Use 0 to let fzip choose automatically.
  mem : Int32
  /// Optional preset dictionary for the inner DEFLATE stream.
  dictionary : FixedArray[Byte]?
}

///|
pub extend ZlibOptions with Debug::{to_repr}

///|
/// Return the default Zlib compression options.
pub fn ZlibOptions::default() -> ZlibOptions {
  { level: 6, mem: 0, dictionary: None, }
}

///|
/// Options for Zlib decompression.
///
/// By default fzip verifies the Adler-32 footer to detect corrupted data. If a
/// dictionary is required, the stream must advertise that requirement and the
/// caller must provide the matching dictionary. The header DICTID is always
/// checked, independently of footer checksum verification.
#derive(Debug)
pub(all) struct UnzlibOptions {
  /// Optional pre-allocated output buffer; when supplied, it must fit the full output.
  out : FixedArray[Byte]?
  /// Optional preset dictionary required by the Zlib stream.
  dictionary : FixedArray[Byte]?
  /// Maximum allowed uncompressed output size.
  max_output_size : Int32
  /// Maximum allowed size of the complete compressed Zlib stream.
  max_input_size : Int32
  /// Whether to verify the Zlib Adler-32 checksum.
  verify_checksum : Bool
}

///|
pub extend UnzlibOptions with Debug::{to_repr}

///|
/// Return the default Zlib decompression options.
pub fn UnzlibOptions::default() -> UnzlibOptions {
  {
    out: None,
    dictionary: None,
    max_output_size: default_max_output_size,
    max_input_size: default_max_input_size,
    verify_checksum: true,
  }
}

///|
/// Options applied to entries written by `zip_sync`.
///
/// The current API applies one set of options to every entry in the archive.
/// `level = 0` stores entries without compression; other levels use DEFLATE.
/// Extra fields are written as `(header_id, data)` pairs.
#derive(Debug)
pub(all) struct ZipEntryOptions {
  /// Compression level, expected to be 0-9; 0 stores entries and non-zero values deflate them.
  level : Int32
  /// Memory level hint for entry compression, expected to be 0-12.
  mem : Int32
  /// ZIP "version made by" operating system code, such as 0 for MS-DOS or 3 for Unix.
  os : Int32
  /// External file attributes written into central directory entries.
  attrs : Int32
  /// Extra fields written to local and central directory headers.
  extra : Array[(Int32, FixedArray[Byte])]
  /// Central directory file comment.
  comment : String
  /// Raw 4-byte MS-DOS modification time/date value written directly into ZIP
  /// headers (low 16 bits = DOS time, high 16 bits = DOS date; not Unix epoch
  /// seconds).
  mtime : Int32
}

///|
pub extend ZipEntryOptions with Debug::{to_repr}

///|
/// Return the default ZIP entry options.
pub fn ZipEntryOptions::default() -> ZipEntryOptions {
  { level: 6, mem: 0, os: 0, attrs: 0, extra: [], comment: "", mtime: 0, }
}

///|
/// Options for ZIP extraction.
///
/// ZIP archives carry CRC-32 values in the central directory. `verify_checksum`
/// enables validation of each extracted entry against those values. It is off
/// by default to preserve the historical `unzip_sync` performance profile; turn
/// it on when archive integrity is not already guaranteed by the caller.
#derive(Debug)
pub(all) struct UnzipOptions {
  /// Whether to verify each extracted ZIP entry against its CRC-32 value.
  verify_checksum : Bool
}

///|
pub extend UnzipOptions with Debug::{to_repr}

///|
/// Return the default ZIP extraction options.
pub fn UnzipOptions::default() -> UnzipOptions {
  { verify_checksum: false, }
}

///|
/// Metadata for an entry returned by `unzip_list`.
#derive(Debug)
pub(all) struct UnzipFileInfo {
  /// Entry path stored in the archive.
  name : String
  /// Compressed size in bytes.
  size : Int32
  /// Uncompressed size in bytes.
  original_size : Int32
  /// ZIP compression method, usually 0 for stored or 8 for deflated.
  compression : Int32
}

///|
pub extend UnzipFileInfo with Debug::{to_repr}
