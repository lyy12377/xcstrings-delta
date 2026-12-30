///|
test "structured substitution and separate width and precision positions" {
  let named = Cursor::{ s: "#@files@ more", i: 0, }
  assert_true(named.specifier() is Named(None, "files"))

  assert_eq(named.i, 8)
  let spec = Cursor::{ s: "3$*1$.*2$f", i: 0, }
  assert_true(
    spec.specifier()
    is Conversion(Some(3), Dynamic(Some(1)), Dynamic(Some(2)), "f", "f"),
  )
}
