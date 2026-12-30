///|
fn plural_row(locale : String, labels : Array[String]) -> Json {
  let units : Map[String, Json] = Map([])
  for label in labels {
    units[label] = {
      "stringUnit": { "state": "translated", "value": "%lld files" },
    }
  }
  {
    "localizations": Json::object(
      Map([(locale, { "variations": { "plural": Json::object(units) } })]),
    ),
  }
}

///|
test "CLDR categories are target-specific and exact-locale only" {
  let cases = [
    ("en", ["one", "other"]),
    ("zh-Hans", ["other"]),
    ("ja", ["other"]),
    ("ru", ["one", "few", "many", "other"]),
    ("pl", ["one", "few", "many", "other"]),
    ("ar", ["zero", "one", "two", "few", "many", "other"]),
  ]
  let strings = Map::from_array(
    cases.map(pair => (pair.0, plural_row(pair.0, pair.1))),
  )
  let catalog : Json = {
    "version": "1.0",
    "sourceLanguage": "fr",
    "strings": Json::object(strings),
  }
  let report = @xcstrings_delta.analyze(catalog.stringify(), {
    locales: cases.map(pair => pair.0),
  })
  assert_eq(report.plurals.length(), 6)
  assert_true(
    report.plurals
    .iter()
    .all(group => {
      group.categories is Some(_) &&
      !group.missing_other &&
      group.missing.is_empty() &&
      group.extra.is_empty()
    }),
  )
  let unsupported : Json = {
    "version": "1.0",
    "sourceLanguage": "en",
    "strings": { "k": plural_row("ru-RU", ["other"]) },
  }
  let skipped = @xcstrings_delta.analyze(unsupported.stringify(), {
    locales: ["ru-RU"],
  })
  assert_true(skipped.plurals[0].categories is None)
  assert_eq(skipped.plurals[0].missing, [])
}

///|
test "device plural diagnostics stay on the affected path" {
  let good : Json = {
    "variations": {
      "plural": { "one": {}, "few": {}, "many": {}, "other": {} },
    },
  }
  let bad : Json = {
    "variations": { "plural": { "one": {}, "many": {}, "invented": {} } },
  }
  let catalog : Json = {
    "version": "1.0",
    "sourceLanguage": "en",
    "strings": {
      "k": {
        "localizations": {
          "ru": { "variations": { "device": { "iphone": good, "ipad": bad } } },
        },
      },
    },
  }
  let analysis = @xcstrings_delta.analyze(catalog.stringify(), {
    locales: ["ru"],
  })
  assert_eq(analysis.plurals.length(), 2)
  let ipad = analysis.plurals[0]
  assert_eq(ipad.path, [("device", "ipad")])
  assert_true(ipad.missing_other)
  assert_eq(ipad.missing, ["few"])
  assert_eq(ipad.extra, ["invented"])
  assert_eq(ipad.categories.unwrap()[1].examples, ["2"])
  assert_eq(ipad.categories.unwrap()[2].examples, ["5"])
  assert_eq(analysis.plurals[1].missing, [])
  assert_false(analysis.blocks())
}
