///|
test "static fields, aliases, and strict lengths" {
  assert_true(@format.scan("中文 日本語 🙂").unwrap().is_empty())
  assert_eq(@format.scan("%% %@ %%").unwrap(), { 1: "@" })
  assert_eq(@format.scan("%2$08.2f").unwrap(), { 2: "f" })
  assert_eq(@format.scan("%.2f %08d %-10s %zu").unwrap(), {
    1: "f",
    2: "d",
    3: "s",
    4: "zu",
  })
  assert_eq(@format.scan("%d %@ %x").unwrap(), { 1: "d", 2: "@", 3: "u" })
  for length in ["", "h", "hh", "l", "ll", "z", "j", "t", "q"] {
    let prefix = if length == "q" { "ll" } else { length }
    for symbol in ["d", "i", "u", "x", "X", "o"] {
      let value = @format.scan("%" + length + symbol).unwrap()
      assert_eq(
        value[1],
        prefix + (if symbol == "d" || symbol == "i" { "d" } else { "u" }),
      )
    }
  }
  for symbol in ["f", "F", "e", "E", "a", "A", "g", "G"] {
    assert_eq(@format.scan("%+#08.3" + symbol).unwrap()[1], "f")
    assert_eq(@format.scan("%L" + symbol).unwrap()[1], "Lf")
  }
  assert_eq(@format.scan("%D %U %O %c %C %s %S %p").unwrap(), {
    1: "d",
    2: "u",
    3: "u",
    4: "c",
    5: "C",
    6: "s",
    7: "S",
    8: "p",
  })
}

///|
test "dynamic order and sparse positions" {
  assert_eq(@format.scan("%*d").unwrap(), { 1: "d", 2: "d" })
  assert_eq(@format.scan("%.*f").unwrap(), { 1: "d", 2: "f" })
  assert_eq(@format.scan("%*.*f").unwrap(), { 1: "d", 2: "d", 3: "f" })
  assert_eq(@format.scan("%3$*1$.*2$f").unwrap(), { 1: "d", 2: "d", 3: "f" })
  assert_eq(@format.scan("%1$*4$.*7$f").unwrap(), { 1: "f", 4: "d", 7: "d" })
  assert_eq(@format.scan("%2$@ %1$d %1$d").unwrap(), { 1: "d", 2: "@" })
  assert_eq(@format.scan("%2147483647$*2$d").unwrap(), {
    2147483647: "d",
    2: "d",
  })
  assert_eq(@format.scan("%1$*1$i").unwrap(), { 1: "d" })
}

///|
test "reject unknown, invalid, conflicting or unsafe syntax" {
  for
    bad in [
      "%", "%1$", "%*", "%1$@ %d", "%0$d", "%01$d", "%$d", "%*2f", "%1$*d", "%*1$d",
      "%1$.*0$f", "%1$*01$d", "%1$*2147483648$d", "%2147483648$d", "%2147483648d",
      "%.9999999999999999999f", "%#@@", "%#@a", "%ll",
    ] {
    guard @format.scan(bad) is Err(msg) else { fail(bad) }
    assert_true(msg.has_prefix("invalid:"))
  }
  for
    bad in [
      "%Q", "%n", "%hn", "%Ln", "%Lx", "%hf", "%ll@", "%lf", "%#s", "%.2c", "%🙂",
      "100% done", "%arg", "%#@files@", "%1$#@files@",
    ] {
    guard @format.scan(bad) is Err(msg) else { fail(bad) }
    assert_true(msg.has_prefix("unsupported:"))
  }
  for bad in ["%1$d %1$@", "%1$*1$f", "%1$.*1$f"] {
    guard @format.scan(bad) is Err(msg) else { fail(bad) }
    assert_true(msg.has_prefix("conflict:"))
  }
}

///|
test "long Unicode, large signatures and truncation" {
  let huge = Array::make(20000, "中文🙂かな%%").join("")
  assert_true(@format.scan(huge).unwrap().is_empty())
  let many = Array::make(10000, "%lld").join("")
  assert_eq(@format.scan(many).unwrap().length(), 10000)
  assert_true(@format.scan(many + "%") is Err(_))
}

///|
/// Linear congruential generator, bounded below Int32 overflow.
test "seed 1729: 1000 valid permutations and 1000 malformed tails" {
  let mut seed = 1729
  fn pick(n : Int32) -> Int32 {
    seed = (seed * 25173 + 13849) % 65536
    seed % n
  }
  let forms = ["d", "i", "lld", "zu", "f", "e", "g", "u", "x"]
  let malformed = [
    "%", "%1$", "%Q", "%0$d", "%n", "%*0$d", "%99999999999$d", "%#@n", "%llf", "%🙂",
  ]
  for _ in 0..<1000 {
    let count = 1 + pick(12)
    let flat = StringBuilder()
    let decorated = StringBuilder()
    let order = Array::makei(count, i => i)
    let specs = Array::makei(count, _ => forms[pick(forms.length())])
    for i, s in specs {
      flat.write_string("%" + s)
      decorated.write_string("%%中%0\{1+pick(99)}.\{pick(10)}\{s}")
      let j = pick(i + 1)
      let t = order[i]
      order[i] = order[j]
      order[j] = t
    }
    let shuffled = StringBuilder()
    for i in order {
      let directive = "%\{i+1}$\{specs[i]}"
      shuffled.write_string(directive + directive)
    }
    let signature = @format.scan(flat.to_string()).unwrap()
    assert_eq(signature.length(), count)
    assert_eq(signature, @format.scan(decorated.to_string()).unwrap())
    assert_eq(signature, @format.scan(shuffled.to_string()).unwrap())
    let noise = ["%", "*", "$", "1", "🙂", "d", "h", ".", "#", "@"]
    let bad = Array::makei(pick(40), _ => noise[pick(noise.length())]).join("") +
      " " +
      malformed[pick(malformed.length())]
    let first = @format.scan(bad)
    assert_true(first is Err(_))
    assert_eq(first, @format.scan(bad))
  }
}
