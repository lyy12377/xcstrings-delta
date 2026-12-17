///|
test "invalid options raise InputError even on empty catalogs" {
  for tags in [[], ["en"], [""], ["  "], ["zh Hans"]] {
    let invalid = try {
      ignore(@xcstrings_delta.check(catalog("{}"), { locales: tags, }))
      false
    } catch {
      @xcstrings_delta.Invalid(message) => message.contains("options.locales")
    }
    assert_true(invalid)
  }
}

///|
test "text quotes unknown states and lists all locales" {
  let rows =
    #|{"k":{"localizations":{"fr":{"stringUnit":{"state":"pending\nreview","value":"do not print"}}}}}
  let text = @xcstrings_delta.render_text(
    @xcstrings_delta.check(catalog(rows), { locales: ["fr", "zh"], }),
  )
  assert_true(text.contains("\"fr\"  errors=0  blocking=0"))
  assert_true(text.contains("\"zh\"  errors=1  blocking=1"))
  assert_true(text.contains("pending\\nreview"))
  assert_false(text.contains("do not print"))
}

///|
test "multiple independent argument mismatches are ordered numerically" {
  let r = @xcstrings_delta.check(pair("%10$d %2$@", "%10$@ %2$f"), {
    locales: ["fr"],
  })
  assert_eq(r.issues.map(i => i.arg_index), [Some(2), Some(10)])
}

///|
test "matching only the supplied target categories is complete" {
  let body =
    #|{"x":{"localizations":{"en":{"variations":{"plural":{"one":{"stringUnit":{"value":"one"}},"other":{"stringUnit":{"value":"%d books"}}}}},"fr":{"variations":{"plural":{"other":{"stringUnit":{"value":"%d livres","state":"translated"}}}}}}}}
  let r = @xcstrings_delta.check(catalog(body), { locales: ["fr"], })
  assert_false(r.partial)
  assert_false(r.blocks())
}
