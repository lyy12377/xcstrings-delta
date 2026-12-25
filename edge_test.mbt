///|
fn catalog(rows : String) -> String {
  (
    $|{"version":"1.0","sourceLanguage":"en","strings":\{rows}}
  )
}

///|
fn reject(text : String, expected : String) -> Unit raise {
  ignore(@xcstrings_delta.check(text, { locales: ["fr"], })) catch {
    @xcstrings_delta.Invalid(msg) => {
      assert_true(msg.contains(expected))
      return
    }
  }
  fail("accepted malformed catalog")
}

///|
test "malformed headers and bad known fields fail with location" {
  reject("{", "head $")
  reject("[]", "head $")
  reject("{\"a\":1,\"a\":2}", "invalid JSON")
  reject("{\"version\":\"2.0\"}", "version")
  reject("{\"version\":\"1.0\",\"sourceLanguage\":\" \"}", "sourceLanguage")
  reject(catalog("[]"), "strings")
  reject(catalog("{\"x\":false}"), "strings[\"x\"]")
  reject(catalog("{\"x\":{\"shouldTranslate\":0}}"), "shouldTranslate")
  reject(catalog("{\"x\":{\"extractionState\":false}}"), "extractionState")
  reject(catalog("{\"x\":{\"localizations\":null}}"), "localizations")
  for
    (data, field) in [
      ("{\"stringUnit\":{}}", "value"),
      ("{\"stringUnit\":{\"value\":5}}", "value"),
      ("{\"stringUnit\":{\"value\":\"a\",\"state\":1}}", "state"),
      ("{\"variations\":{\"device\":1}}", "device"),
      ("{\"substitutions\":{\"x\":{\"argNum\":\"2\"}}}", "argNum"),
      (
        "{\"substitutions\":{\"x\":{\"formatSpecifier\":false}}}", "formatSpecifier",
      ),
    ] {
    reject(catalog("{\"k\":{\"localizations\":{\"fr\":" + data + "}}}"), field)
  }
}

///|
test "empty catalogs, missing source, empty record, unknown variation" {
  let opts : @xcstrings_delta.Options = { locales: ["fr"], }
  let empty = @xcstrings_delta.check(catalog("{}"), opts)
  assert_false(empty.blocks())
  assert_false(empty.partial)
  let rows =
    #|{"":{"localizations":{"fr":{}}},"User %@":{"localizations":{"fr":{"stringUnit":{"state":"translated","value":"Hello"}}}},"x":{"localizations":{"fr":{"variations":{"future":{}}}}}}
  let r = @xcstrings_delta.check(catalog(rows), opts)
  assert_false(r.blocks())
  assert_true(r.issues.is_empty())
  assert_eq(r.skips.length(), 3)
  assert_eq(r.skips[0].key, "")
  assert_eq(r.skips[1].reason, "no explicit source")
  assert_eq(r.skips[2].path, [("variation", "future")])
}

///|
test "losing a locale retires leaf issues without hiding the gap" {
  let d = @xcstrings_delta.diff(pair("%lld", "%@"), catalog("{\"k\":{}}"), {
    locales: ["fr", "ko", "fr"],
  })
  assert_eq(d.summary.by_locale["fr"].retired, 1)
  assert_eq(d.summary.by_locale["fr"].introduced, 1)
  assert_eq(d.summary.by_locale["ko"].existing, 1)
  assert_eq(d.summary.blocking_errors, 1)
  assert_eq(d.issues[0].reason, Some("locale removed"))
}

///|
test "blank localization closes the direct gap only" {
  let r = @xcstrings_delta.diff(catalog("{\"k\":{}}"), pair("A", "　"), {
    locales: ["fr"],
  })
  assert_eq(r.summary.statuses.resolved, 1)
  assert_eq(r.summary.statuses.introduced, 1)
  assert_false(r.blocks())
  assert_true(r.partial)
}

///|
test "branch disappearance and locale-specific categories" {
  let before =
    #|{"k":{"localizations":{"en":{"variations":{"plural":{"one":{"stringUnit":{"value":"%d"}}}}},"fr":{"variations":{"plural":{"one":{"stringUnit":{"value":"%@","state":"translated"}}}}}}}}
  let after =
    #|{"k":{"localizations":{"en":{"variations":{"plural":{"one":{"stringUnit":{"value":"%d"}}}}},"fr":{"variations":{"plural":{"other":{"stringUnit":{"value":"%@","state":"translated"}}}}}}}}
  let r = @xcstrings_delta.diff(catalog(before), catalog(after), {
    locales: ["fr"],
  })
  assert_eq(r.issues.length(), 1)
  assert_eq(r.issues[0].reason, Some("branch removed"))
  assert_eq(r.skips[0].path, [("plural", "other")])
  assert_false(r.blocks())
}

///|
test "JSON order and special keys do not affect identity or render order" {
  let a =
    #|{"x.y/\"\n😀":{},"x":{"localizations":{"en":{}}}}
  let b =
    #|{"x":{"localizations":{"en":{}}},"x.y/\"\n😀":{}}
  let opts : @xcstrings_delta.Options = { locales: ["fr", "de-DE"], }
  let r = @xcstrings_delta.diff(catalog(a), catalog(b), opts)
  let s = @xcstrings_delta.diff(catalog(b), catalog(a), opts)
  assert_eq(r.summary.statuses.existing, 4)
  assert_eq(@xcstrings_delta.render_json(r), @xcstrings_delta.render_json(s))
  assert_eq(@xcstrings_delta.render_text(r), @xcstrings_delta.render_text(s))
  assert_eq(r.locales, ["de-DE", "fr"])
}

///|
test "untranslated, unknown and absent states are warnings" {
  for state in ["new", "needs_review", "untranslated", "custom"] {
    let rows =
      $|{"x":{"localizations":{"fr":{"stringUnit":{"state":"\{state}","value":"OK"}}}}}
    let r = @xcstrings_delta.check(catalog(rows), { locales: ["fr"], })
    assert_eq(r.issues[0].actual, Some(state))
    assert_eq(r.issues[0].severity, "warning")
    assert_false(r.blocks())
  }
}

///|
test "only a skipped baseline still marks a diff partial" {
  let r = @xcstrings_delta.diff(pair("%d", "%.2Q"), pair("%d", "%d"), {
    locales: ["fr"],
  })
  assert_true(r.partial)
  assert_eq(r.skips[0].side, "base")
  assert_true(r.issues.is_empty())
}
