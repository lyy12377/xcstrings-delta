///|
fn named_catalog(main : String, definitions : Json) -> String {
  let head : Json = {
    "stringUnit": { "state": "translated", "value": @json.to_json(main) },
    "substitutions": definitions,
  }
  let text : Json = {
    "sourceLanguage": "en",
    "version": "1.0",
    "strings": {
      "files.count": {
        "localizations": {
          "en": {
            "stringUnit": { "state": "translated", "value": "%lld files" },
          },
          "fr": head,
        },
      },
    },
  }
  text.stringify()
}

///|
test "repeated named references bind once, including %arg in their branch" {
  let text = named_catalog("%#@x@ %#@x@", {
    "x": {
      "argNum": 1,
      "formatSpecifier": "lld",
      "variations": {
        "plural": {
          "other": {
            "stringUnit": { "state": "translated", "value": "%arg fichiers" },
          },
        },
      },
    },
  })
  let result = @xcstrings_delta.analyze(text, { locales: ["fr"], })
  assert_eq(result.report.summary.current_errors, 0)
  assert_eq(result.coverage.head.unverified, 2)
  assert_eq(result.substitutions.length(), 2)
  assert_eq(result.substitutions[0].offsets, [0, 6])
  assert_eq(result.substitutions[0].index, Some(1))
  assert_eq(result.substitutions[0].kind, Some("lld"))
  assert_eq(result.substitutions[1].path, [
    ("substitution", "x"),
    ("plural", "other"),
  ])
  assert_eq(result.substitutions[1].offsets, [0])
}

///|
test "unknown, conflicting, nested and unusable named substitutions retain evidence" {
  let text = named_catalog("%#@missing@ %#@missing@ %2$#@x@ %#@y@ %1$d", {
    "x": {
      "argNum": 1,
      "formatSpecifier": "lld",
      "stringUnit": { "value": "%#@cycle@" },
    },
    "y": {
      "argNum": 1,
      "formatSpecifier": "f",
      "stringUnit": { "value": "%arg" },
    },
    "unknown": {
      "argNum": 0,
      "formatSpecifier": "lld",
      "stringUnit": { "value": "?" },
    },
    "unused": {
      "argNum": 3,
      "formatSpecifier": "lld",
      "stringUnit": { "value": "%arg" },
    },
  })
  let report = @xcstrings_delta.analyze(text, { locales: ["fr"], })
  let findings = report.substitutions
  let undefined = findings.filter(item => item.rule == "substitution_undefined")
  assert_eq(undefined.length(), 1)
  assert_eq(undefined[0].name, "missing")
  assert_eq(undefined[0].offsets.length(), 2)
  assert_eq(
    findings.filter(item => item.rule == "substitution_conflict").length(),
    2,
  )
  assert_true(
    findings
    .iter()
    .any(item => item.name == "cycle" && item.rule == "substitution_unverified"),
  )
  assert_true(
    findings
    .iter()
    .any(item => {
      item.name == "unknown" && item.rule == "substitution_unverified"
    }),
  )
  assert_true(
    findings
    .iter()
    .any(item => item.name == "unused" && item.rule == "substitution_unused"),
  )
  assert_false(report.blocks())
}

///|
test "outer named signatures compare by slot, independent of names and order" {
  let text =
    #|{"version":"1.0","sourceLanguage":"en","strings":{"k":{"localizations":{
    #|"en":{"stringUnit":{"value":"%#@count@ %2$@"},"substitutions":{"count":{"argNum":1,"formatSpecifier":"lld","stringUnit":{"value":"%arg"}}}},
    #|"fr":{"stringUnit":{"value":"%2$@ %1$#@nombre@"},"substitutions":{"nombre":{"argNum":1,"formatSpecifier":"lld","stringUnit":{"value":"%arg"}}}}
    #|}}}}
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let correct = @xcstrings_delta.analyze(text, opts)
  assert_true(
    correct.substitutions
    .iter()
    .all(finding => finding.rule == "substitution_bound"),
  )
  let changed = text.replace_all(
    old="\"nombre\":{\"argNum\":1,\"formatSpecifier\":\"lld\"",
    new="\"nombre\":{\"argNum\":1,\"formatSpecifier\":\"f\"",
  )
  let report = @xcstrings_delta.analyze(changed, opts)
  let disagreements = report.substitutions.filter(finding => {
    finding.rule == "substitution_signature_mismatch"
  })
  assert_eq(disagreements.length(), 1)
  assert_eq(disagreements[0].index, Some(1))
  assert_eq(disagreements[0].kind, Some("f"))
  assert_false(report.blocks())
  assert_eq(report.coverage.head.unverified, 2)
}

///|
test "expansion budget stops long standalone named input" {
  let main = Array::make(257, "%#@x@").join(" ")
  let text = named_catalog(main, {
    "x": {
      "argNum": 1,
      "formatSpecifier": "d",
      "stringUnit": { "value": "%arg" },
    },
  })
  let report = @xcstrings_delta.analyze(text, { locales: ["fr"], })
  assert_true(
    report.substitutions
    .iter()
    .any(finding => {
      finding.rule == "substitution_unverified" &&
      finding.reason == "substitution token limit"
    }),
  )
  assert_false(report.blocks())
}
