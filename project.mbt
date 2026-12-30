///|
/// One real catalog against an absent side. Validate it under its actual side.
pub fn one_sided(
  text : String,
  options : Options,
  deleted~ : Bool,
) -> Report raise InputError {
  analyze_one_sided(text, options, deleted~).report
}

///|
pub fn analyze_one_sided(
  text : String,
  options : Options,
  deleted~ : Bool,
  fail_on_coverage_loss~ : Bool = false,
  key_candidate~ : Bool = false,
) -> Analysis raise InputError {
  let side = if deleted { "base" } else { "head" }
  let catalog = parse_catalog(text, side)
  let tags = normalize(options, catalog.source)
  let scan = scan_catalog(catalog, tags, side)
  let issues = scan.issues.map(i => {
    if deleted {
      Issue::{ ..i, status: "retired", reason: Some("catalog removed"), }
    } else {
      Issue::{ ..i, status: "introduced", }
    }
  })
  let checks = if deleted {
    coverage(scan.checks, Map([]), Some(catalog), None, diff=true)
  } else {
    coverage(Map([]), scan.checks, None, Some(catalog), diff=true)
  }
  {
    report: finish("diff", catalog.source, tags, { ..scan, issues, }),
    coverage: checks,
    substitutions: inspect_substitutions(catalog, tags, side),
    candidates: candidate_checks(catalog, tags, side, key_candidate),
    key_candidate,
    plurals: if deleted {
      []
    } else {
      inspect_plurals(catalog, tags)
    },
    fail_on_coverage_loss,
  }
}

///|
pub(all) struct CatalogReport {
  change : String
  base_path : String?
  head_path : String?
  report : Report
}

///|
pub struct ProjectReport {
  mode : String
  base : String?
  head : String?
  locales : Array[String]
  catalogs : Array[CatalogReport]
  summary : Summary
  skip_count : Int32
}

///|
/// Only roll up final statuses. Identity matching never crosses a file boundary.
pub fn aggregate(
  mode : String,
  base : String?,
  head : String?,
  options : Options,
  catalogs : Array[CatalogReport],
) -> ProjectReport raise InputError {
  let locales = normalize(options, "")
  let by_locale : Map[String, Counts] = Map([])
  for tag in locales {
    by_locale[tag] = zero()
  }
  let mut totals = zero()
  let mut skip_count = 0
  let sorted = catalogs.copy()
  sorted.sort_by((a, b) => {
    let p = a.head_path.unwrap_or(a.base_path.unwrap_or(""))
    let q = b.head_path.unwrap_or(b.base_path.unwrap_or(""))
    p.lexical_compare(q)
  })
  for file in sorted {
    guard file.report.locales == locales else {
      raise Invalid("Mismatched project locales")
    }
    skip_count += file.report.skips.length()
    for i in file.report.issues {
      totals = count(totals, i)
      by_locale[i.locale] = count(by_locale[i.locale], i)
    }
  }
  {
    mode,
    base,
    head,
    locales,
    catalogs: sorted,
    skip_count,
    summary: {
      current_errors: totals.current_errors,
      blocking_errors: totals.blocking_errors,
      statuses: totals,
      by_locale,
    },
  }
}

///|
fn nullable(s : String?) -> Json {
  match s {
    Some(v) => @json.to_json(v)
    None => @json.null
  }
}

///|
pub impl ToJson for CatalogReport with fn to_json(self) -> Json {
  {
    "change": @json.to_json(self.change),
    "basePath": nullable(self.base_path),
    "headPath": nullable(self.head_path),
    "report": @json.to_json(self.report),
  }
}

///|
pub impl ToJson for ProjectReport with fn to_json(self) -> Json {
  let summary = self.summary
  {
    "schemaVersion": 1,
    "kind": "project",
    "mode": @json.to_json(self.mode),
    "base": nullable(self.base),
    "head": nullable(self.head),
    "locales": @json.to_json(self.locales),
    "partial": @json.to_json(self.skip_count > 0),
    "summary": {
      "catalogCount": @json.to_json(self.catalogs.length()),
      "skipCount": @json.to_json(self.skip_count),
      "blockingErrors": @json.to_json(summary.blocking_errors),
      "currentErrors": @json.to_json(summary.current_errors),
      "statuses": @json.to_json(summary.statuses),
      "byLocale": @json.to_json(summary.by_locale),
    },
    "catalogs": @json.to_json(self.catalogs),
  }
}

///|
pub fn ProjectReport::render(self : ProjectReport, json~ : Bool) -> String {
  if json {
    return @json.to_json(self).stringify()
  }
  let lines = [
    "\{self.mode}  catalogs=\{self.catalogs.length()}  current errors=\{self.summary.current_errors}  blocking=\{self.summary.blocking_errors}  skips=\{self.skip_count}",
  ]
  for tag in self.locales {
    let c = self.summary.by_locale[tag]
    lines.push(
      "  \{quote(tag)}  errors=\{c.current_errors}  blocking=\{c.blocking_errors}",
    )
  }
  for file in self.catalogs {
    lines.push(
      "\{file.change} \{nullable(file.base_path).stringify()} -> \{nullable(file.head_path).stringify()}",
    )
    lines.push(render_text(file.report))
  }
  lines.join("\n")
}
