///|
fn compare_location(
  l1 : String,
  l2 : String,
  k1 : String,
  k2 : String,
  a : Array[(String, String)],
  b : Array[(String, String)],
) -> Int32 {
  let locale = l1.lexical_compare(l2)
  if locale != 0 {
    return locale
  }
  let key = k1.lexical_compare(k2)
  if key != 0 {
    return key
  }
  for i = 0; i < a.length() && i < b.length(); i = i + 1 {
    let kind = a[i].0.lexical_compare(b[i].0)
    if kind != 0 {
      return kind
    }
    let label = a[i].1.lexical_compare(b[i].1)
    if label != 0 {
      return label
    }
  }
  a.length().compare(b.length())
}

///|
fn zero() -> Counts {
  {
    current_errors: 0,
    blocking_errors: 0,
    current: 0,
    introduced: 0,
    existing: 0,
    resolved: 0,
    retired: 0,
  }
}

///|
fn count(c : Counts, i : Issue) -> Counts {
  let blocking = i.status == "current" || i.status == "introduced"
  let error = i.severity == "error"
  let next = {
    ..c,
    current_errors: c.current_errors +
    (if error && (blocking || i.status == "existing") { 1 } else { 0 }),
    blocking_errors: c.blocking_errors + (if blocking && error { 1 } else { 0 }),
  }
  match i.status {
    "current" => { ..next, current: c.current + 1, }
    "introduced" => { ..next, introduced: c.introduced + 1, }
    "existing" => { ..next, existing: c.existing + 1, }
    "resolved" => { ..next, resolved: c.resolved + 1, }
    _ => { ..next, retired: c.retired + 1, }
  }
}

///|
fn finish(
  mode : String,
  source : String,
  tags : Array[String],
  scan : Scan,
) -> Report {
  let by_locale : Map[String, Counts] = Map([])
  for tag in tags {
    by_locale[tag] = zero()
  }
  let mut statuses = zero()
  scan.issues.sort_by((a, b) => {
    let loc = compare_location(a.locale, b.locale, a.key, b.key, a.path, b.path)
    if loc != 0 {
      return loc
    }
    let rule = a.rule.lexical_compare(b.rule)
    if rule != 0 {
      return rule
    }
    let index = a.arg_index.unwrap_or(0).compare(b.arg_index.unwrap_or(0))
    if index != 0 {
      return index
    }
    a.status.lexical_compare(b.status)
  })
  scan.skips.sort_by((a, b) => {
    let loc = compare_location(a.locale, b.locale, a.key, b.key, a.path, b.path)
    if loc != 0 {
      return loc
    }
    let side = a.side.lexical_compare(b.side)
    if side != 0 {
      return side
    }
    a.reason.lexical_compare(b.reason)
  })
  for i in scan.issues {
    statuses = count(statuses, i)
    by_locale[i.locale] = count(by_locale[i.locale], i)
  }
  {
    schema_version: 1,
    mode,
    source_language: source,
    locales: tags,
    partial: !scan.skips.is_empty(),
    summary: {
      current_errors: statuses.current_errors,
      blocking_errors: statuses.blocking_errors,
      statuses,
      by_locale,
    },
    issues: scan.issues,
    skips: scan.skips,
  }
}
