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
      scan.skip(loc, "source: \{reason}")
      return
    }
    Ok(args) => args
  }
  let actual = match @format.scan(target) {
    Err(reason) => {
      scan.skip(loc, "target: \{reason}")
      return
    }
    Ok(args) => args
  }
  scan.comparable[loc] = true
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
}
