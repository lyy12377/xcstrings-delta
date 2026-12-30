///|
priv struct Entry {
  excluded : String?
  records : Map[String, Tree]
}

///|
priv struct Catalog {
  source : String
  entries : Map[String, Entry]
}

///|
fn object(value : Json?, at : String) -> Map[String, Json] raise InputError {
  guard value is Some(Object(fields)) else {
    raise Invalid("\{at}: expected object")
  }
  fields
}

///|
fn optional_object(
  value : Json?,
  at : String,
) -> Map[String, Json] raise InputError {
  if value is None {
    {}
  } else {
    object(value, at)
  }
}

///|
fn field(value : Json?, at : String) -> String raise InputError {
  guard value is Some(String(s)) else {
    raise Invalid("\{at}: expected string")
  }
  s
}

///|
fn quote(s : String) -> String {
  @json.to_json(s).stringify()
}

///|
fn parse_catalog(text : String, side : String) -> Catalog raise InputError {
  let data = @json.parse(text, reject_duplicate_keys=true) catch {
    _ => raise Invalid("\{side} $: invalid JSON or duplicate key")
  }
  let root = object(Some(data), "\{side} $")
  let version = field(root.get("version"), "\{side} $.version")
  guard version == "1.0" || version == "1.1" else {
    raise Invalid("\{side} $.version: expected 1.0 or 1.1")
  }
  let source = field(root.get("sourceLanguage"), "\{side} $.sourceLanguage")
  guard !source.is_empty() && !source.iter().any(Char::is_whitespace) else {
    raise Invalid("\{side} $.sourceLanguage: invalid tag")
  }
  let strings = object(root.get("strings"), "\{side} $.strings")
  let entries = Map([])
  for key, item in strings {
    let at = "\{side} $.strings[\{quote(key)}]"
    let row = object(Some(item), at)
    let translate = match row.get("shouldTranslate") {
      None => true
      Some(True) => true
      Some(False) => false
      _ => raise Invalid("\{at}.shouldTranslate: expected boolean")
    }
    let stale = match row.get("extractionState") {
      None => false
      v => field(v, "\{at}.extractionState") == "stale"
    }
    let excluded = if !translate {
      Some("shouldTranslate=false")
    } else if stale {
      Some("stale")
    } else {
      None
    }
    let raw = optional_object(row.get("localizations"), "\{at}.localizations")
    let records = Map([])
    for locale, record in raw {
      let tree = Tree::{
        leaves: Map([]),
        gaps: [],
        plurals: [],
        substitutions: [],
      }
      walk(tree, record, [], "\{at}.localizations[\{quote(locale)}]")
      records[locale] = tree
    }
    entries[key] = Entry::{ excluded, records, }
  }
  { source, entries, }
}

///|
fn normalize(
  options : Options,
  source : String,
) -> Array[String] raise InputError {
  let unique : Map[String, Bool] = Map([])
  guard !options.locales.is_empty() else {
    raise Invalid("options.locales: supply --locale TAG")
  }
  for tag in options.locales {
    guard !tag.is_empty() && !tag.iter().any(Char::is_whitespace) else {
      raise Invalid("options.locales: invalid tag")
    }
    guard tag != source else {
      raise Invalid("options.locales: cannot select sourceLanguage")
    }
    unique[tag] = true
  }
  let tags = unique.keys().to_array()
  tags.sort_by(String::lexical_compare)
  tags
}
