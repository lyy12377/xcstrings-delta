///|
/// Keep all components structural, including substitution names and branch order.
#derive(Hash, Eq)
priv struct Identity {
  key : String
  locale : String
  path : Array[(String, String)]
  rule : String
  index : Int32?
}

///|
fn Issue::identity(i : Issue) -> Identity {
  {
    key: i.key,
    locale: i.locale,
    path: i.path,
    rule: i.rule,
    index: i.arg_index,
  }
}

///|
fn retirement(i : Issue, head : Catalog, after : Scan) -> String? {
  guard head.entries.get(i.key) is Some(entry) else {
    return Some("key removed")
  }
  if entry.excluded is Some(reason) {
    return Some(reason)
  }
  if i.rule == "missing_locale" {
    return None
  }
  if !entry.records.contains(i.locale) {
    return Some("locale removed")
  }
  if !entry.records[i.locale].leaves.contains(i.path) {
    return Some("branch removed")
  }
  if i.arg_index is Some(_) &&
    !after.comparable.contains({
      side: "head",
      key: i.key,
      locale: i.locale,
      path: i.path,
    }) {
    return Some("argument check unavailable")
  }
  None
}

///|
fn compare_scans(before : Scan, after : Scan, head : Catalog) -> Scan {
  let remaining : Map[Identity, Issue] = Map([])
  for i in before.issues {
    remaining[i.identity()] = i
  }
  let issues = []
  for i in after.issues {
    let status = if remaining.remove_and_get(i.identity()) is Some(_) {
      "existing"
    } else {
      "introduced"
    }
    issues.push(Issue::{ ..i, status, })
  }
  for _, i in remaining {
    let reason = retirement(i, head, after)
    let status = if reason is None { "resolved" } else { "retired" }
    issues.push(Issue::{ ..i, status, reason, })
  }
  { issues, skips: before.skips + after.skips, comparable: after.comparable, }
}
