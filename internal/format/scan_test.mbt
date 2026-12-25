///|
test "numbering, literal percent and unicode" {
  let a = @format.scan("👋 %@ %% %d %lld %f").unwrap()
  let b = @format.scan("%3$lld %2$d %4$f %1$@ %1$@").unwrap()
  assert_eq(a, b)
  assert_eq(a.length(), 4)
  assert_eq(a[3], "lld")
  let c = @format.scan("100%%").unwrap()
  assert_true(c.is_empty())
}

///|
test "discard incomplete scans" {
  for
    bad in [
      "%@ %1$d", "%1$d %1$@", "%.2Q", "%*3d", "%#@name@", "%", "%Ls", "%0$d", "%01$d",
      "%2147483648$@", "%9999999999999999999$d", "%1$", "%d %@ %Q",
    ] {
    assert_true(@format.scan(bad) is Err(_))
  }
  let a = @format.scan("%2147483647$d").unwrap()
  assert_eq(a[2147483647], "d")
}
