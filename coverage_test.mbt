///|
test "argument coverage survives changes without issues" {
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let good = pair("%lld files", "%lld 个文件")
  let unknown = pair("%lld files", "%.2Q 个文件")
  let before = @xcstrings_delta.analyze(good, opts)
  assert_eq(before.coverage.base is None, true)
  assert_eq(before.coverage.head.checked_pass, 1)
  let report = @xcstrings_delta.analyze_diff(good, unknown, opts)
  assert_eq(report.report.summary.current_errors, 0)
  assert_eq(report.blocks(), false)
  assert_eq(report.coverage.lost(), 1)
  let check = report.coverage.checks[0]
  assert_eq(check.head.state, "unverified")
  assert_eq(check.base.unwrap().state, "checked_pass")
  assert_eq(check.head.expected.unwrap()[0].kind, "lld")
  assert_eq(check.head.actual is None, true)
  assert_eq(
    @xcstrings_delta.render_json(report.report),
    @xcstrings_delta.render_json(@xcstrings_delta.diff(good, unknown, opts)),
  )
  let strict = @xcstrings_delta.analyze_diff(
    good,
    unknown,
    opts,
    fail_on_coverage_loss=true,
  )
  assert_eq(strict.blocks(), true)
  let recovered = @xcstrings_delta.analyze_diff(
    unknown,
    good,
    opts,
    fail_on_coverage_loss=true,
  )
  assert_eq(recovered.coverage.transitions["gained"], 1)
  assert_eq(recovered.blocks(), false)
  let same = @xcstrings_delta.analyze_diff(good, good, opts)
  assert_eq(same.coverage.transitions["still_checked"], 1)
  let same_unknown = @xcstrings_delta.analyze_diff(unknown, unknown, opts)
  assert_eq(same_unknown.coverage.transitions["still_unverified"], 1)
}

///|
test "failures are checked once per leaf and repair preserves issue status" {
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let bad = pair("%lld %@ files", "%@")
  let repair = pair("%lld %@ files", "%lld %@ 个文件")
  let report = @xcstrings_delta.analyze_diff(
    bad,
    repair,
    opts,
    fail_on_coverage_loss=true,
  )
  assert_eq(report.coverage.base.unwrap().checked_fail, 1)
  assert_eq(report.coverage.head.checked_pass, 1)
  assert_eq(report.coverage.transitions["still_checked"], 1)
  assert_eq(report.report.summary.statuses.resolved, 2)
  assert_eq(report.blocks(), false)
  let blank = @xcstrings_delta.analyze_diff(
    bad,
    pair("%lld %@ files", " "),
    opts,
  )
  assert_eq(blank.coverage.checks[0].head.reason, Some("blank target"))
  assert_eq(blank.coverage.lost(), 1)
  assert_eq(blank.report.summary.statuses.retired, 2)
}
