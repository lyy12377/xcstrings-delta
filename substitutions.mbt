///|
priv struct SubstitutionDef {
  name : String
  owner : Array[(String, String)]
  index : Int32?
  spec : String?
}

///|
pub struct SubstitutionFinding {
  side : String
  key : String
  locale : String
  path : Array[(String, String)]
  rule : String
  severity : String
  name : String
  reason : String
  offsets : Array[Int32]
  index : Int32?
  kind : String?
}

///|
fn substitution_finding(
  loc : Location,
  rule : String,
  name : String,
  reason : String,
  offsets : Array[Int32],
  index~ : Int32? = None,
  kind~ : String? = None,
) -> SubstitutionFinding {
  {
    side: loc.side,
    key: loc.key,
    locale: loc.locale,
    path: loc.path,
    rule,
    severity: if rule == "substitution_bound" || rule == "substitution_unused" {
      "info"
    } else {
      "warning"
    },
    name,
    reason,
    offsets,
    index,
    kind,
  }
}

///|
fn resolve_reference(
  loc : Location,
  name : String,
  offsets : Array[Int32],
  definitions : Map[String, SubstitutionDef],
  nested : Bool,
) -> SubstitutionFinding {
  if nested {
    return substitution_finding(
      loc, "substitution_unverified", name, "nested references exceed the supported expansion depth",
      offsets,
    )
  }
  guard definitions.get(name) is Some(def) else {
    return substitution_finding(
      loc, "substitution_undefined", name, "no definition in the localization", offsets,
    )
  }
  guard def.index is Some(index) &&
    def.spec.bind(@format.catalog_kind) is Some(kind) else {
    return substitution_finding(
      loc, "substitution_unverified", name, "definition needs a positive argNum and a supported formatSpecifier",
      offsets,
    )
  }
  substitution_finding(
    loc,
    "substitution_bound",
    name,
    "static slot binding",
    offsets,
    index=Some(index),
    kind=Some(kind),
  )
}

///|
fn SubstitutionFinding::conflict(
  self : SubstitutionFinding,
  reason : String,
) -> SubstitutionFinding {
  { ..self, rule: "substitution_conflict", severity: "warning", reason, }
}

///|
fn has_substitution_syntax(value : String) -> Bool {
  value.contains("#@") ||
  value.contains("%arg") ||
  (value.contains("$arg") && value.contains("%"))
}

///|
fn inspect_substitution_leaf(
  value : String,
  loc : Location,
  defs : Map[String, SubstitutionDef],
  nested_defs : Bool,
  findings : Array[SubstitutionFinding],
  used : Map[String, Bool],
) -> (Bool, Map[Int32, String]?) {
  let tokens = match @format.catalog_tokens(value) {
    Ok(tokens) => tokens
    Err(reason) => {
      if has_substitution_syntax(value) {
        findings.push(
          substitution_finding(loc, "substitution_unverified", "", reason, []),
        )
      }
      return (false, None)
    }
  }
  let owners = loc.path.filter(segment => segment.0 == "substitution")
  let named : Map[String, Array[(Int32, Int32?)]] = Map([])
  let inner = []
  let ordinary = []
  for token in tokens {
    match token {
      Reference(offset, position, name) => {
        if !named.contains(name) {
          named[name] = []
        }
        named[name].push((offset, position))
        used[name] = true
      }
      SubstitutionArgument(offset, position) => inner.push((offset, position))
      Slot(offset, position, kind) => ordinary.push((offset, position, kind))
    }
  }
  let bound : Map[Int32, SubstitutionFinding] = Map([])
  let slots : Map[Int32, String] = Map([])
  let mut verified = !named.is_empty() &&
    inner.is_empty() &&
    loc.path.is_empty()
  for name, references in named {
    let offsets = references.map(reference => reference.0)
    let result = resolve_reference(
      loc,
      name,
      offsets,
      defs,
      !owners.is_empty() || (!loc.path.is_empty() && nested_defs),
    )
    if result.index is Some(index) && result.kind is Some(kind) {
      if references
        .iter()
        .any(reference => reference.1 is Some(n) && n != index) {
        findings.push(
          result.conflict("reference position disagrees with argNum"),
        )
        verified = false
        continue
      }
      if bound.get(index) is Some(old) && old.kind != Some(kind) {
        findings.push(
          result.conflict(
            "incompatible definitions bind the same argument slot",
          ),
        )
        verified = false
        continue
      }
      bound[index] = result
      slots[index] = kind
    } else {
      verified = false
    }
    findings.push(result)
  }
  let mut ambiguous = false
  for (offset, position, kind) in ordinary {
    match position {
      Some(index) => {
        if slots.get(index) is Some(previous) && previous != kind {
          verified = false
        }
        if bound.get(index) is Some(reference) && reference.kind != Some(kind) {
          findings.push({
            ..reference.conflict(
              "explicit argument has a different type at the substitution slot",
            ),
            offsets: [offset],
          })
        }
        slots[index] = kind
      }
      None => ambiguous = ambiguous || !named.is_empty()
    }
  }
  if ambiguous {
    findings.push(
      substitution_finding(
        loc,
        "substitution_unverified",
        "",
        "implicit ordinary positions mixed with named references",
        [],
      ),
    )
  }
  if !inner.is_empty() {
    let name = owners.last().map(segment => segment.1).unwrap_or("")
    let offsets = inner.map(reference => reference.0)
    let result = resolve_reference(
      loc,
      name,
      offsets,
      defs,
      owners.length() > 1 || nested_defs,
    )
    if owners.is_empty() ||
      result.index is None ||
      inner.iter().any(reference => reference.1 is Some(_)) {
      findings.push(
        substitution_finding(
          loc, "substitution_unverified", name, "%arg needs one enclosing definition and no explicit position",
          offsets,
        ),
      )
    } else {
      findings.push({
        ..result,
        reason: "%arg uses the enclosing definition's slot",
      })
    }
  }
  (true, if verified && !ambiguous { Some(slots) } else { None })
}

///|
fn inspect_substitution_tree(
  tree : Tree,
  root : Location,
  findings : Array[SubstitutionFinding],
) -> Map[Int32, String]? {
  let defs : Map[String, SubstitutionDef] = Map([])
  let used : Map[String, Bool] = Map([])
  let mut nested = false
  for def in tree.substitutions {
    if def.owner.is_empty() {
      defs[def.name] = def
    } else {
      nested = true
    }
  }
  let mut complete = tree.gaps.is_empty() && tree.leaves.contains([]) && !nested
  let mut signature = None
  for path, leaf in tree.leaves {
    if !tree.substitutions.is_empty() || has_substitution_syntax(leaf.value) {
      let (parsed, outer) = inspect_substitution_leaf(
        leaf.value,
        { ..root, path, },
        defs,
        nested,
        findings,
        used,
      )
      if !parsed {
        complete = false
      }
      if path.is_empty() {
        signature = outer
      }
    }
  }
  for name, def in defs {
    if !used.contains(name) {
      if def.index is None || def.spec.bind(@format.catalog_kind) is None {
        findings.push(
          substitution_finding(
            root,
            "substitution_unverified",
            name,
            "definition needs a positive argNum and a supported formatSpecifier",
            [],
          ),
        )
      } else if complete {
        findings.push(
          substitution_finding(
            root,
            "substitution_unused",
            name,
            "no supported leaf references the definition",
            [],
          ),
        )
      }
    }
  }
  signature
}

///|
fn inspect_substitutions(
  catalog : Catalog,
  tags : Array[String],
  side : String,
) -> Array[SubstitutionFinding] {
  let findings = []
  for key, entry in catalog.entries {
    if entry.excluded is Some(_) {
      continue
    }
    let source = entry.records
      .get(catalog.source)
      .bind(tree => {
        inspect_substitution_tree(
          tree,
          { side, key, locale: catalog.source, path: [], },
          findings,
        )
      })
    for locale in tags {
      guard entry.records.get(locale) is Some(tree) else { continue }
      let loc : Location = { side, key, locale, path: [], }
      let target = inspect_substitution_tree(tree, loc, findings)
      if source is Some(expected) && target is Some(actual) {
        for change in compare_signatures(expected, actual) {
          findings.push(
            substitution_finding(
              loc,
              "substitution_signature_mismatch",
              "",
              "outer slot \{change.index}: \{change.message}",
              [],
              index=Some(change.index),
              kind=change.actual,
            ),
          )
        }
      }
    }
  }
  findings.sort_by((a, b) => {
    let loc = compare_location(a.locale, b.locale, a.key, b.key, a.path, b.path)
    if loc != 0 {
      return loc
    }
    let name = a.name.lexical_compare(b.name)
    if name != 0 {
      return name
    }
    let rule = a.rule.lexical_compare(b.rule)
    if rule != 0 {
      return rule
    }
    a.index.unwrap_or(0).compare(b.index.unwrap_or(0))
  })
  findings
}

///|
pub impl ToJson for SubstitutionFinding with fn to_json(self) -> Json {
  {
    "side": @json.to_json(self.side),
    "key": @json.to_json(self.key),
    "locale": @json.to_json(self.locale),
    "path": @json.to_json(self.path),
    "rule": @json.to_json(self.rule),
    "severity": @json.to_json(self.severity),
    "name": @json.to_json(self.name),
    "reason": @json.to_json(self.reason),
    "offsets": @json.to_json(self.offsets),
    "argIndex": optional_json(self.index),
    "kind": nullable(self.kind),
  }
}
