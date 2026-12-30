///|
priv struct Scan {
  issues : Array[Issue]
  skips : Array[Skip]
  checks : Map[Location, CheckEvidence]
}

///|
fn Scan::unverified(
  self : Scan,
  loc : Location,
  reason : String,
  source : Bool,
) -> Unit {
  self.skip(loc, reason)
  self.checks[loc] = {
    state: "unverified",
    reason: Some(reason),
    source: if source {
      "explicit"
    } else {
      "unknown"
    },
    expected: None,
    actual: None,
  }
}

///|
#derive(Hash, Eq)
priv struct Location {
  side : String
  key : String
  locale : String
  path : Array[(String, String)]
}

///|
fn Scan::skip(self : Scan, loc : Location, reason : String) -> Unit {
  self.skips.push({
    side: loc.side,
    key: loc.key,
    locale: loc.locale,
    path: loc.path,
    reason,
  })
}

///|
fn Scan::emit(
  self : Scan,
  loc : Location,
  rule : String,
  message : String,
  warning~ : Bool = false,
  index~ : Int32? = None,
  expected~ : String? = None,
  actual~ : String? = None,
) -> Unit {
  self.issues.push({
    status: "current",
    severity: if warning {
      "warning"
    } else {
      "error"
    },
    rule,
    key: loc.key,
    locale: loc.locale,
    path: loc.path,
    arg_index: index,
    message,
    expected,
    actual,
    reason: None,
  })
}

///|
fn inspect_leaf(
  scan : Scan,
  loc : Location,
  leaf : Leaf,
  source : Tree?,
) -> Unit {
  let original = source.bind(tree => tree.leaves.get(loc.path))
  if leaf.state != Some("translated") {
    scan.emit(
      loc,
      "review_state",
      "Review translation state",
      warning=true,
      actual=leaf.state,
    )
  }
  if leaf.value.iter().all(Char::is_whitespace) {
    scan.emit(loc, "empty_value", "Blank translation", warning=true)
    scan.unverified(loc, "blank target", original is Some(_))
    return
  }
  guard source is Some(_) else {
    scan.unverified(loc, "no explicit source", false)
    return
  }
  guard original is Some(original) else {
    scan.unverified(loc, "no matching source branch", false)
    return
  }
  if original.value.iter().all(Char::is_whitespace) {
    scan.unverified(loc, "blank source", true)
    return
  }
  compare_args(scan, loc, original.value, leaf.value)
}

///|
fn scan_catalog(catalog : Catalog, tags : Array[String], side : String) -> Scan {
  let scan = Scan::{ issues: [], skips: [], checks: Map([]), }
  for key, entry in catalog.entries {
    if entry.excluded is Some(_) {
      continue
    }
    let source = entry.records.get(catalog.source)
    for locale in tags {
      let root = Location::{ side, key, locale, path: [], }
      guard entry.records.get(locale) is Some(tree) else {
        scan.emit(root, "missing_locale", "No direct localization")
        continue
      }
      for gap in tree.gaps {
        scan.skip({ ..root, path: gap.0, }, gap.1)
      }
      if source is Some(src) {
        for gap in src.gaps {
          if gap.1 == "unknown variation" {
            scan.skip({ ..root, path: gap.0, }, "unknown source variation")
          }
        }
      }
      for path, leaf in tree.leaves {
        inspect_leaf(scan, { ..root, path, }, leaf, source)
      }
    }
  }
  scan
}
