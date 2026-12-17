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
  scan.issues.sort_by_key(i => {
    (i.locale, i.key, i.path, i.rule, i.arg_index.unwrap_or(0), i.status)
  })
  scan.skips.sort_by_key(s => (s.locale, s.key, s.path, s.side, s.reason))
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
