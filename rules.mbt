///|
priv struct Scan {
  issues : Array[Issue]
  skips : Array[Skip]
}

///|
fn analyze(catalog : Catalog, tags : Array[String]) -> Scan {
  let scan = Scan::{ issues: [], skips: [], }
  for key, entry in catalog.entries {
    if entry.excluded is Some(_) {
      continue
    }
    for locale in tags {
      if !entry.records.contains(locale) {
        scan.issues.push({
          status: "current",
          severity: "error",
          rule: "missing_locale",
          key,
          locale,
          path: [],
          arg_index: None,
          message: "No direct localization",
          expected: None,
          actual: None,
          reason: None,
        })
      }
    }
  }
  scan
}
