///|
test "allow empty keys and retain exclusion reasons" {
  let c = parse_catalog(
    (
      #|{"version":"1.0","sourceLanguage":"en","strings":{"":{},"x":{"shouldTranslate":false},"y":{"extractionState":"stale"}}}
    ),
    "head",
  )
  assert_true(c.entries[""].records.is_empty())
  assert_eq(c.entries["x"].excluded, Some("shouldTranslate=false"))
  assert_eq(c.entries["y"].excluded, Some("stale"))
  assert_eq(normalize({ locales: ["zh", "ja", "zh"], }, c.source), ["ja", "zh"])
}
