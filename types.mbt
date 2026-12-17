///|
/// Exact target language tags.
pub(all) struct Options {
  locales : Array[String]
}

///|
/// Invalid options or malformed input with a side and field location.
#derive(Debug)
pub(all) suberror InputError {
  Invalid(String)
}
