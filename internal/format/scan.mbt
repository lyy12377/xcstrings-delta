///|
/// Cursor offsets are UTF-16 code units. Only ASCII syntax is consumed.
priv struct Cursor {
  s : String
  mut i : Int32
}

///|
priv suberror Failure {
  Invalid(String)
  Unsupported(String)
  Conflict(String)
}

///|
priv enum Field {
  Absent
  Static
  Dynamic(Int32?)
}

///|
priv enum Specifier {
  Named(Int32?, String)
  CatalogArgument(Int32?)
  Conversion(Int32?, Field, Field, String, String)
}

///|
priv enum Binding {
  Width(Int32?)
  Precision(Int32?)
  Value(Int32?, String, String)
}

///|
fn Cursor::eat(c : Cursor, token : String) -> Bool {
  if c.s[c.i:].has_prefix(token) {
    c.i += token.length()
    true
  } else {
    false
  }
}

///|
fn Cursor::number(c : Cursor) -> Int32? raise Failure {
  let start = c.i
  let mut n = 0
  while c.i < c.s.length() && c.s[c.i] >= '0' && c.s[c.i] <= '9' {
    let d = c.s[c.i].to_int() - 48
    guard n <= (2147483647 - d) / 10 else { raise Invalid("numeric overflow") }
    n = n * 10 + d
    c.i += 1
  }
  if start == c.i {
    None
  } else {
    Some(n)
  }
}

///|
fn Cursor::position(c : Cursor, star~ : Bool) -> Int32? raise Failure {
  let start = c.i
  let n = c.number()
  if c.eat("$") {
    guard n is Some(index) && index > 0 && c.s[start] != '0' else {
      raise Invalid("invalid argument index")
    }
    return n
  }
  if star && n is Some(_) {
    raise Invalid("invalid dynamic position")
  }
  c.i = start
  None
}

///|
fn Cursor::field(c : Cursor, precision~ : Bool) -> Field raise Failure {
  if c.eat("*") {
    return Dynamic(c.position(star=true))
  }
  match c.number() {
    Some(_) => Static
    None => if precision { Static } else { Absent }
  }
}

///|
/// Returns the spelling of the argument's canonical type. Keep distinct
/// lengths even where a particular platform uses identical representations.
fn canonical(length : String, conv : String) -> String raise Failure {
  let prefix = if length == "q" { "ll" } else { length }
  match conv {
    "d" | "i" | "u" | "x" | "X" | "o" => {
      guard prefix is ("" | "hh" | "h" | "l" | "ll" | "z" | "j" | "t") else {
        raise Unsupported("integer length")
      }
      prefix + (if conv == "d" || conv == "i" { "d" } else { "u" })
    }
    "f" | "F" | "e" | "E" | "g" | "G" | "a" | "A" => {
      guard length == "" || length == "L" else {
        raise Unsupported("floating length")
      }
      length + "f"
    }
    "D" | "U" | "O" | "@" | "c" | "C" | "s" | "S" | "p" => {
      guard length == "" else {
        raise Unsupported("length/conversion combination")
      }
      match conv {
        "D" => "d"
        "U" | "O" => "u"
        _ => conv
      }
    }
    "n" => raise Unsupported("write-back conversion")
    _ => raise Unsupported("unknown conversion")
  }
}

///|
fn Cursor::specifier(
  c : Cursor,
  catalog~ : Bool = false,
) -> Specifier raise Failure {
  let position = c.position(star=false)
  if c.eat("#@") {
    let start = c.i
    while c.i < c.s.length() && c.s[c.i] != '@' {
      c.i += 1
    }
    guard c.i < c.s.length() else {
      raise Invalid("malformed named substitution")
    }
    let name = c.s[start:c.i].to_owned()
    c.i += 1
    return Named(position, name)
  }
  if c.s[c.i:].has_prefix("arg") {
    if catalog {
      c.i += 3
      if c.i < c.s.length() {
        let next = c.s[c.i]
        guard !((next >= 'a' && next <= 'z') ||
          (next >= 'A' && next <= 'Z') ||
          next == '_') else {
          raise Unsupported("ambiguous catalog substitution argument")
        }
      }
      return CatalogArgument(position)
    }
    raise Unsupported("catalog substitution argument")
  }
  // Do not interpret prose like "100% done" as a space-flag directive.
  let mut numeric = false
  let mut sign = false
  let mut alternate = false
  while true {
    if c.eat("-") {
      continue
    }
    if c.eat("0") {
      numeric = true
      continue
    }
    if c.eat("+") {
      sign = true
      continue
    }
    if c.eat("#") {
      alternate = true
      continue
    }
    break
  }
  let width = c.field(precision=false)
  let precision = if c.eat(".") { c.field(precision=true) } else { Absent }
  let start = c.i
  for token in ["hh", "ll", "h", "l", "q", "j", "t", "z", "L"] {
    if c.eat(token) {
      break
    }
  }
  let length = c.s[start:c.i].to_owned()
  guard c.i < c.s.length() else { raise Invalid("truncated format") }
  guard c.s[c.i].to_int() < 128 else {
    raise Unsupported("non-ASCII conversion")
  }
  let conv = c.s[c.i:c.i + 1].to_owned()
  c.i += 1
  let kind = canonical(length, conv)
  let float = kind == "f" || kind == "Lf"
  let signed = kind.has_suffix("d")
  let integer = signed || kind.has_suffix("u")
  if (numeric && !integer && !float) ||
    (sign && !signed && !float) ||
    (alternate && !float && !(conv is ("x" | "X" | "o" | "O"))) {
    raise Unsupported("flag/conversion combination")
  }
  if !(precision is Absent) && !integer && !float && conv != "s" {
    raise Unsupported("precision/conversion combination")
  }
  Conversion(position, width, precision, length + conv, kind)
}

///|
priv struct Resolver {
  args : Map[Int32, String]
  mut explicit : Bool?
  mut next : Int32
}

///|
fn Resolver::bind(r : Resolver, binding : Binding) -> Unit raise Failure {
  let (position, kind, spelling) = match binding {
    Width(p) => (p, "d", "width")
    Precision(p) => (p, "d", "precision")
    Value(p, raw, ty) => (p, ty, "%" + raw)
  }
  let numbered = position is Some(_)
  if r.explicit is Some(previous) && previous != numbered {
    raise Invalid("mixed argument numbering")
  }
  r.explicit = Some(numbered)
  let index = position.unwrap_or(r.next)
  if !numbered {
    r.next += 1
  }
  if r.args.get(index) is Some(old) && old != kind {
    raise Conflict(spelling)
  }
  r.args[index] = kind
}

///|
fn resolve(s : String) -> Map[Int32, String] raise Failure {
  let r = Resolver::{ args: Map([]), explicit: None, next: 1, }
  let c = Cursor::{ s, i: 0, }
  while c.i < s.length() {
    let percent = s[c.i] == '%'
    c.i += 1
    if !percent || c.eat("%") {
      continue
    }
    if c.i == s.length() {
      raise Invalid("bare percent")
    }
    match c.specifier() {
      Named(_, name) => {
        if name.is_empty() {
          raise Invalid("empty substitution name")
        }
        raise Unsupported("named substitution")
      }
      CatalogArgument(_) => raise Unsupported("catalog substitution argument")
      Conversion(position, width, precision, raw, kind) => {
        match width {
          Dynamic(p) => r.bind(Width(p))
          Static | Absent => ()
        }
        if precision is Dynamic(p) {
          r.bind(Precision(p))
        }
        r.bind(Value(position, raw, kind))
      }
    }
  }
  r.args
}

///|
/// Sparse, all-or-nothing argument signature. No formatting is executed.
pub fn scan(s : String) -> Result[Map[Int32, String], String] {
  Ok(resolve(s)) catch {
    Unsupported(reason) => Err("unsupported: " + reason)
    Invalid(reason) => Err("invalid: " + reason)
    Conflict(spelling) =>
      Err("conflict: conflicting argument reuse for " + spelling)
  }
}
