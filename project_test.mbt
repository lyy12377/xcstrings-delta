///|
test "one-sided transitions preserve coverage side and never match across files" {
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let text = pair("%d", "%@")
  let removed = @xcstrings_delta.one_sided(text, opts, deleted=true)
  let added = @xcstrings_delta.one_sided(text, opts, deleted=false)
  let r = @xcstrings_delta.aggregate("git-diff", Some("a"), Some("b"), opts, [
    { change: "added", base_path: None, head_path: Some("b"), report: added, },
    {
      change: "deleted",
      base_path: Some("a"),
      head_path: None,
      report: removed,
    },
  ])
  assert_eq(r.catalogs[0].base_path, Some("a"))
  assert_eq(r.summary.statuses.retired, 1)
  assert_eq(r.summary.statuses.introduced, 1)
  assert_eq(r.summary.by_locale["fr"].blocking_errors, 1)
  assert_eq(
    @xcstrings_delta.one_sided(pair("%", "%d"), opts, deleted=true).skips[0].side,
    "base",
  )
}
