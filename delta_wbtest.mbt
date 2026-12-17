///|
test "removal and exclusion are not fixes" {
  let old =
    #|{"sourceLanguage":"en","version":"1.0","strings":{"gone":{},"stale":{},"fixed":{},"old":{}}}
  let new =
    #|{"sourceLanguage":"en","version":"1.1","strings":{"stale":{"extractionState":"stale"},"fixed":{"localizations":{"ko":{}}},"old":{},"added":{}}}
  let r = diff(old, new, { locales: ["ko"], })
  assert_eq(r.summary.blocking_errors, 1)
  assert_eq(r.summary.statuses.resolved, 1)
  assert_eq(r.summary.statuses.retired, 2)
  assert_eq(r.summary.statuses.existing, 1)
  assert_eq(r.issues[2].reason, Some("key removed"))
  assert_false(diff(new, new, { locales: ["ko"], }).blocks())
}
