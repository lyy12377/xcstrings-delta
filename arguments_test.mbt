///|
fn pair(src : String, dest : String) -> String {
  (
    $|{"sourceLanguage":"en","version":"1.1","strings":{"k":{"localizations":{"en":{"stringUnit":{"value":"\{src}"}},"fr":{"stringUnit":{"value":"\{dest}","state":"translated"}}}}}}
  )
}

///|
test "one error per argument index" {
  let r = @xcstrings_delta.check(pair("User %@ %lld", "用户 %2$d %3$f"), {
    locales: ["fr"],
  })
  assert_eq(r.summary.current_errors, 3)
  assert_eq(r.issues.map(i => i.rule), [
    "argument_extra", "argument_missing", "argument_type",
  ])
  assert_eq(r.issues.map(i => i.arg_index), [Some(3), Some(1), Some(2)])
  let missing = @xcstrings_delta.check(pair("User %@", "用户"), {
    locales: ["fr"],
  })
  assert_eq(missing.issues[0].rule, "argument_missing")
}

///|
test "identity ignores values but retirement depends on coverage" {
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let old = pair("%lld", "%@")
  let r = @xcstrings_delta.diff(old, pair("%lld", "%f"), opts)
  assert_false(r.blocks())
  assert_eq(r.issues[0].actual, Some("f"))
  assert_eq(r.issues[0].status, "existing")
  for
    now in [
      pair("%lld", "%.2Q"),
      pair("%lld", " "),
      pair("", "%@"),
      pair("%#@n@", "%@"),
    ] {
    let d = @xcstrings_delta.diff(old, now, opts)
    assert_true(d.partial)
    assert_eq(d.summary.statuses.retired, 1)
    assert_eq(d.summary.statuses.resolved, 0)
  }
  assert_eq(
    @xcstrings_delta.diff(old, pair("%lld", "%lld"), opts).summary.statuses.resolved,
    1,
  )
}
