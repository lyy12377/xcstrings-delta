///|
/// Check a single in-memory string catalog. All current errors block.
pub fn check(text : String, options : Options) -> Report raise InputError {
  analyze(text, options).report
}

///|
pub fn analyze(
  text : String,
  options : Options,
  key_candidate~ : Bool = false,
) -> Analysis raise InputError {
  let catalog = parse_catalog(text, "head")
  let tags = normalize(options, catalog.source)
  let scan = scan_catalog(catalog, tags, "head")
  {
    report: finish("check", catalog.source, tags, scan),
    coverage: coverage(Map([]), scan.checks, None, Some(catalog), diff=false),
    plurals: inspect_plurals(catalog, tags),
    substitutions: inspect_substitutions(catalog, tags, "head"),
    candidates: candidate_checks(catalog, tags, "head", key_candidate),
    key_candidate,
    fail_on_coverage_loss: false,
  }
}

///|
/// Compare independently checked catalogs. Only newly introduced errors block.
pub fn diff(
  base_text : String,
  head_text : String,
  options : Options,
) -> Report raise InputError {
  analyze_diff(base_text, head_text, options).report
}

///|
pub fn analyze_diff(
  base_text : String,
  head_text : String,
  options : Options,
  fail_on_coverage_loss~ : Bool = false,
  key_candidate~ : Bool = false,
) -> Analysis raise InputError {
  let base = parse_catalog(base_text, "base")
  let head = parse_catalog(head_text, "head")
  guard base.source == head.source else {
    raise Invalid("head $.sourceLanguage: must match base $.sourceLanguage")
  }
  let tags = normalize(options, head.source)
  let before = scan_catalog(base, tags, "base")
  let after = scan_catalog(head, tags, "head")
  {
    report: finish(
      "diff",
      head.source,
      tags,
      compare_scans(before, after, head),
    ),
    coverage: coverage(
      before.checks,
      after.checks,
      Some(base),
      Some(head),
      diff=true,
    ),
    plurals: inspect_plurals(head, tags),
    substitutions: inspect_substitutions(base, tags, "base") +
    inspect_substitutions(head, tags, "head"),
    candidates: candidate_checks(base, tags, "base", key_candidate) +
    candidate_checks(head, tags, "head", key_candidate),
    key_candidate,
    fail_on_coverage_loss,
  }
}
