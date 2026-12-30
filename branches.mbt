///|
priv struct Leaf {
  value : String
  state : String?
}

///|
priv struct Tree {
  leaves : Map[Array[(String, String)], Leaf]
  gaps : Array[(Array[(String, String)], String)]
  plurals : Array[(Array[(String, String)], Array[String])]
  substitutions : Array[SubstitutionDef]
}

///|
/// Path arrays are immutable once used as map keys.
fn walk(
  tree : Tree,
  node : Json,
  path : Array[(String, String)],
  at : String,
) -> Unit raise InputError {
  guard path.length() <= 32 else {
    raise Invalid("\{at}: branch depth exceeds 32")
  }
  let fields = object(Some(node), at)
  if fields.get("stringUnit") is Some(unit) {
    let data = object(Some(unit), "\{at}.stringUnit")
    let value = field(data.get("value"), "\{at}.stringUnit.value")
    let state = match data.get("state") {
      None => None
      s => Some(field(s, "\{at}.stringUnit.state"))
    }
    tree.leaves[path] = { value, state, }
  }
  let variations = optional_object(fields.get("variations"), "\{at}.variations")
  for kind, branch in variations {
    let location = "\{at}.variations[\{quote(kind)}]"
    if kind != "plural" && kind != "device" {
      tree.gaps.push((path + [("variation", kind)], "unknown variation"))
      continue
    }
    let choices = object(Some(branch), location)
    if kind == "plural" {
      let names = choices.keys().to_array()
      names.sort_by(String::lexical_compare)
      tree.plurals.push((path, names))
    }
    if choices.is_empty() {
      tree.gaps.push((path, "empty \{kind} variation"))
    }
    for label, child in choices {
      walk(tree, child, path + [(kind, label)], "\{location}[\{quote(label)}]")
    }
  }
  let subs = optional_object(fields.get("substitutions"), "\{at}.substitutions")
  for name, child in subs {
    let location = "\{at}.substitutions[\{quote(name)}]"
    let details = object(Some(child), location)
    let spec = match details.get("formatSpecifier") {
      None => None
      Some(spec) => Some(field(Some(spec), "\{location}.formatSpecifier"))
    }
    let index = if details.get("argNum") is Some(arg) {
      guard arg is Number(n, ..) && n.is_finite() && n.trunc() == n else {
        raise Invalid("\{location}.argNum: expected integer")
      }
      if n >= 1.0 && n <= 2147483647.0 {
        Some(n.to_int())
      } else {
        None
      }
    } else {
      None
    }
    tree.substitutions.push({ name, owner: path, index, spec, })
    walk(tree, child, path + [("substitution", name)], location)
  }
  if !fields.contains("stringUnit") && variations.is_empty() && subs.is_empty() {
    tree.gaps.push((path, "no recognized string unit"))
  }
}
