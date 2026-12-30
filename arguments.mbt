///|
/// Both scans must finish before any argument errors are emitted.
fn compare_args(
  scan : Scan,
  loc : Location,
  source : String,
  target : String,
) -> Unit {
  let expected = match @format.scan(source) {
    Err(reason) => {
      scan.unverified(loc, "source: \{reason}", true)
      return
    }
    Ok(args) => args
  }
  let actual = match @format.scan(target) {
    Err(reason) => {
      scan.unverified(loc, "target: \{reason}", true)
      scan.checks[loc] = {
        ..scan.checks[loc],
        expected: Some(signature(expected)),
      }
      return
    }
    Ok(args) => args
  }
  let start = scan.issues.length()
  for n, kind in expected {
    match actual.get(n) {
      None =>
        scan.emit(
          loc,
          "argument_missing",
          "Missing %\{kind}",
          index=Some(n),
          expected=Some(kind),
        )
      Some(other) =>
        if kind != other {
          scan.emit(
            loc,
            "argument_type",
            "Expected %\{kind}, found %\{other}",
            index=Some(n),
            expected=Some(kind),
            actual=Some(other),
          )
        }
    }
  }
  for n, kind in actual {
    if !expected.contains(n) {
      scan.emit(
        loc,
        "argument_extra",
        "Unexpected %\{kind}",
        index=Some(n),
        actual=Some(kind),
      )
    }
  }
  scan.checks[loc] = {
    state: if scan.issues.length() == start {
      "checked_pass"
    } else {
      "checked_fail"
    },
    source: "explicit",
    reason: None,
    expected: Some(signature(expected)),
    actual: Some(signature(actual)),
  }
}
