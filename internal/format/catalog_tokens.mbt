///|
pub enum CatalogToken {
  Reference(Int32, Int32?, String)
  SubstitutionArgument(Int32, Int32?)
  Slot(Int32, Int32?, String)
}

///|
fn tokenize_catalog(s : String) -> Array[CatalogToken] raise Failure {
  let cursor = Cursor::{ s, i: 0, }
  let tokens = []
  let mut directives = 0
  while cursor.i < s.length() {
    let start = cursor.i
    let percent = s[start] == '%'
    cursor.i += 1
    if !percent || cursor.eat("%") {
      continue
    }
    guard directives < 256 else {
      raise Unsupported("substitution token limit")
    }
    directives += 1
    match cursor.specifier(catalog=true) {
      Named(position, name) => {
        guard !name.is_empty() else { raise Invalid("empty substitution name") }
        tokens.push(Reference(start, position, name))
      }
      CatalogArgument(position) =>
        tokens.push(SubstitutionArgument(start, position))
      Conversion(position, width, precision, _, kind) => {
        if width is Dynamic(p) {
          tokens.push(Slot(start, p, "d"))
        }
        if precision is Dynamic(p) {
          tokens.push(Slot(start, p, "d"))
        }
        tokens.push(Slot(start, position, kind))
      }
    }
  }
  tokens
}

///|
pub fn catalog_tokens(s : String) -> Result[Array[CatalogToken], String] {
  Ok(tokenize_catalog(s)) catch {
    Invalid(reason) | Unsupported(reason) | Conflict(reason) => Err(reason)
  }
}

///|
pub fn catalog_kind(spec : String) -> String? {
  let s = if spec.has_prefix("%") { spec } else { "%" + spec }
  let cursor = Cursor::{ s, i: 1, }
  try cursor.specifier() catch {
    _ => None
  } noraise {
    Conversion(None, Absent, Absent, _, kind) if cursor.i == s.length() =>
      Some(kind)
    _ => None
  }
}
