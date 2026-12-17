///|
test "device inside plural, substitution beside a unit, review and partial" {
  let r = @xcstrings_delta.check(
    (
      #|{"version":"1.1","sourceLanguage":"en","strings":{"menu":{"localizations":{"ko":{
      #| "stringUnit":{"state":"translated","value":"Title"},
      #| "variations":{"plural":{"other":{"variations":{"device":{"iphone":{"stringUnit":{"value":"  ","state":"new"}}}}}}},
      #| "substitutions":{"n":{"variations":{"plural":{"other":{"stringUnit":{"value":"N"}}}}}}
      #|}}}}}
    ),
    { locales: ["ko"], },
  )
  assert_false(r.blocks())
  assert_true(r.partial)
  assert_eq(r.issues.length(), 3)
  assert_eq(r.issues[0].path, [("plural", "other"), ("device", "iphone")])
  assert_eq(r.issues[1].actual, Some("new"))
  assert_eq(r.issues[2].path, [("substitution", "n"), ("plural", "other")])
  assert_eq(r.skips.length(), 3)
}
