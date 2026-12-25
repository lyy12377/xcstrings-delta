///|
test "compatible conversions, reordering, precision and reuse" {
  for
    (a, b) in [
      ("%.2f", "%.3f"),
      ("%08d", "%d"),
      ("%@ %lld", "%2$lld %1$@"),
      ("%@", "%1$@ %1$@"),
      ("%i", "%d"),
      ("%e", "%f"),
      ("%#x", "%u"),
      ("%qd", "%lld"),
      ("%*.*f", "%3$*1$.*2$f"),
    ] {
    let r = @xcstrings_delta.check(pair(a, b), { locales: ["fr"], })
    assert_false(r.partial)
    assert_true(r.issues.is_empty())
  }
}

///|
test "type and count mismatches retain exact rule and index" {
  for
    (a, b, expected) in [
      ("%.2f", "%@", [("argument_type", 1)]),
      ("%@ %lld", "%1$lld %2$@", [("argument_type", 1), ("argument_type", 2)]),
      ("%lld %@", "%lld", [("argument_missing", 2)]),
      ("%@", "%@ %d", [("argument_extra", 2)]),
      ("%lld", "%d", [("argument_type", 1)]),
      ("%d", "%u", [("argument_type", 1)]),
      ("%s", "%S", [("argument_type", 1)]),
      (
        "%*.*f",
        "%.2f",
        [("argument_missing", 2), ("argument_missing", 3), ("argument_type", 1)],
      ),
    ] {
    let r = @xcstrings_delta.check(pair(a, b), { locales: ["fr"], })
    assert_false(r.partial)
    assert_eq(r.issues.map(i => (i.rule, i.arg_index.unwrap())), expected)
  }
}

///|
test "V1 precision skips now remain comparable on either side" {
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let a = @xcstrings_delta.diff(pair("%lld", "%@"), pair("%lld", "%.2f"), opts)
  assert_false(a.partial)
  assert_eq(a.summary.statuses.existing, 1)
  assert_eq(a.issues[0].actual, Some("f"))
  let b = @xcstrings_delta.diff(pair("%d", "%.2f"), pair("%d", "%d"), opts)
  assert_false(b.partial)
  assert_eq(b.summary.statuses.resolved, 1)
}

///|
test "never use a partial signature on either side" {
  for s in ["%@ %d %Q", "%@ %d %", "%1$d %1$@", "%#@files@", "%arg"] {
    for text in [pair(s, "%f"), pair("%f", s)] {
      let r = @xcstrings_delta.check(text, { locales: ["fr"], })
      assert_true(r.partial)
      assert_eq(r.skips.length(), 1)
      assert_true(r.issues.is_empty())
    }
  }
}
