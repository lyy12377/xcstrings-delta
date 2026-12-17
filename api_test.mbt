///|
test "direct gaps per exact locale" {
  let report = @xcstrings_delta.check(
    (
      #|{"version":"1.1","sourceLanguage":"en","strings":{"x":{},"a":{"shouldTranslate":false}}}
    ),
    { locales: ["ko", "ko", "KO"], },
  )
  assert_true(report.blocks())
  assert_eq(report.summary.blocking_errors, 2)
  assert_eq(report.issues[0].locale, "KO")
  assert_true(
    @xcstrings_delta.render_json(report).contains("\"schemaVersion\":1"),
  )
}
