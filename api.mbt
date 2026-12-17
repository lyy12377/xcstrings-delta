///|
/// Check a single in-memory string catalog. All current errors block.
pub fn check(text : String, options : Options) -> Report raise InputError {
  let catalog = parse_catalog(text, "head")
  let tags = normalize(options, catalog.source)
  finish("check", catalog.source, tags, analyze(catalog, tags, "head"))
}

///|
/// Compare independently checked catalogs. Only newly introduced errors block.
pub fn diff(
  base_text : String,
  head_text : String,
  options : Options,
) -> Report raise InputError {
  let base = parse_catalog(base_text, "base")
  let head = parse_catalog(head_text, "head")
  guard base.source == head.source else {
    raise Invalid("head $.sourceLanguage: must match base $.sourceLanguage")
  }
  let tags = normalize(options, head.source)
  let before = analyze(base, tags, "base")
  let after = analyze(head, tags, "head")
  finish("diff", head.source, tags, compare_scans(before, after, head))
}
