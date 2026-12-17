///|
/// Check a single in-memory string catalog. All current errors block.
pub fn check(text : String, options : Options) -> Report raise InputError {
  let catalog = parse_catalog(text, "head")
  let tags = normalize(options, catalog.source)
  finish("check", catalog.source, tags, analyze(catalog, tags))
}
