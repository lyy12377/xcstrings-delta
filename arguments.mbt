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
  let differences = compare_signatures(expected, actual)
  for change in differences {
    scan.emit(
      loc,
      change.rule,
      change.message,
      index=Some(change.index),
      expected=change.expected,
      actual=change.actual,
    )
  }
  scan.checks[loc] = {
    state: if differences.is_empty() {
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

///|
priv struct SignatureDifference {
  rule : String
  message : String
  index : Int32
  expected : String?
  actual : String?
}

///|
fn compare_signatures(
  expected : Map[Int32, String],
  actual : Map[Int32, String],
) -> Array[SignatureDifference] {
  let changes = []
  for index, kind in expected {
    match actual.get(index) {
      None =>
        changes.push({
          rule: "argument_missing",
          message: "Missing %\{kind}",
          index,
          expected: Some(kind),
          actual: None,
        })
      Some(other) =>
        if other != kind {
          changes.push({
            rule: "argument_type",
            message: "Expected %\{kind}, found %\{other}",
            index,
            expected: Some(kind),
            actual: Some(other),
          })
        }
    }
  }
  for index, kind in actual {
    if !expected.contains(index) {
      changes.push({
        rule: "argument_extra",
        message: "Unexpected %\{kind}",
        index,
        expected: None,
        actual: Some(kind),
      })
    }
  }
  changes
}
