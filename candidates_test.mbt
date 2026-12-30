///|
test "candidate keys leave confirmed coverage and the decision intact" {
  let text =
    #|{"version":"1.0","sourceLanguage":"en","strings":{
    #|"%lld files":{"localizations":{"fr":{"stringUnit":{"value":"%@ fichiers","state":"translated"}}}},
    #|"%lld folders":{"localizations":{"fr":{"stringUnit":{"value":"%.2Q dossiers","state":"translated"}}}},
    #|"%@ legacy":{"localizations":{"en":{"stringUnit":{"value":"%lld source"}},"fr":{"stringUnit":{"value":"%lld fichiers","state":"translated"}}}},
    #|"files.count":{"localizations":{"fr":{"stringUnit":{"value":"%lld fichiers"}}}},
    #|"100%%":{"localizations":{"fr":{"stringUnit":{"value":"100%%"}}}},
    #|"%lld nested":{"localizations":{"fr":{"variations":{"plural":{"other":{"stringUnit":{"value":"%lld"}}}}}}}
    #|}}
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let official = @xcstrings_delta.analyze(text, opts)
  let enabled = @xcstrings_delta.analyze(text, opts, key_candidate=true)
  assert_eq(official.candidates.length(), 0)
  assert_eq(enabled.candidates.map(item => item.key), [
    "%lld files", "%lld folders",
  ])
  assert_eq(enabled.candidates.map(item => item.evidence.state), [
    "checked_fail", "unverified",
  ])
  assert_eq(
    enabled.coverage.head.checked_pass,
    official.coverage.head.checked_pass,
  )
  assert_eq(enabled.coverage.head.unverified, official.coverage.head.unverified)
  assert_eq(
    @xcstrings_delta.render_json(enabled.report),
    @xcstrings_delta.render_json(official.report),
  )
  assert_eq(enabled.blocks(), official.blocks())
}
