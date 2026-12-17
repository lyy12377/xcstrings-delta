///|
/// All-or-nothing scan. Sparse indices never drive memory allocation.
pub fn scan(s : String) -> Result[Map[Int32, String], String] {
  let args : Map[Int32, String] = Map([])
  let mut explicit = None
  let mut next = 1
  let mut i = 0
  while i < s.length() {
    if s[i] != '%' {
      i += 1
      continue
    }
    i += 1
    if i == s.length() {
      return Err("bare percent")
    }
    if s[i] == '%' {
      i += 1
      continue
    }
    let start = i
    let mut index = 0
    while i < s.length() && s[i] >= '0' && s[i] <= '9' {
      let digit = s[i].to_int() - 48
      if index > (2147483647 - digit) / 10 {
        return Err("argument index overflow")
      }
      index = index * 10 + digit
      i += 1
    }
    let numbered = i != start
    if numbered {
      if i == s.length() || s[i] != '$' {
        return Err("unsupported width or position")
      }
      if index == 0 || s[start] == '0' {
        return Err("invalid argument index")
      }
      i += 1
    } else {
      index = next
      next += 1
    }
    if explicit is Some(previous) && previous != numbered {
      return Err("mixed argument numbering")
    }
    explicit = Some(numbered)
    let rest = s[i:]
    let kind = if rest.has_prefix("lld") {
      "lld"
    } else if rest.has_prefix("@") {
      "@"
    } else if rest.has_prefix("d") {
      "d"
    } else if rest.has_prefix("f") {
      "f"
    } else if rest.has_prefix("#@") {
      return Err("named substitution")
    } else {
      return Err("unsupported format")
    }
    i += kind.length()
    if args.get(index) is Some(old) && old != kind {
      return Err("conflicting argument reuse")
    }
    args[index] = kind
  }
  Ok(args)
}
