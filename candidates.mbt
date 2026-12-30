///|
pub struct CandidateCheck {
  side : String
  key : String
  locale : String
  evidence : CheckEvidence
}

///|
fn candidate_checks(
  catalog : Catalog,
  tags : Array[String],
  side : String,
  enabled : Bool,
) -> Array[CandidateCheck] {
  if !enabled {
    return []
  }
  let results : Array[CandidateCheck] = []
  for key, entry in catalog.entries {
    if entry.excluded is Some(_) ||
      entry.records.contains(catalog.source) ||
      !key.contains("%") {
      continue
    }
    guard @format.scan(key) is Ok(expected) && !expected.is_empty() else {
      continue
    }
    for locale in tags {
      guard entry.records.get(locale) is Some(tree) &&
        tree.leaves.length() == 1 &&
        tree.gaps.is_empty() &&
        tree.plurals.is_empty() &&
        tree.substitutions.is_empty() &&
        tree.leaves.get([]) is Some(leaf) &&
        !leaf.value.iter().all(Char::is_whitespace) else {
        continue
      }
      let (state, reason, actual) = match @format.scan(leaf.value) {
        Err(reason) => ("unverified", Some("target: " + reason), None)
        Ok(actual) =>
          (
            if same_signature(expected, actual) {
              "checked_pass"
            } else {
              "checked_fail"
            },
            None,
            Some(signature(actual)),
          )
      }
      results.push({
        side,
        key,
        locale,
        evidence: {
          source: "key_candidate",
          state,
          reason,
          expected: Some(signature(expected)),
          actual,
        },
      })
    }
  }
  results.sort_by((a, b) => {
    compare_location(a.locale, b.locale, a.key, b.key, [], [])
  })
  results
}

///|
fn same_signature(
  left : Map[Int32, String],
  right : Map[Int32, String],
) -> Bool {
  left.length() == right.length() &&
  left.iter().all(pair => right.get(pair.0) == Some(pair.1))
}

///|
pub impl ToJson for CandidateCheck with fn to_json(self) -> Json {
  {
    "side": @json.to_json(self.side),
    "key": @json.to_json(self.key),
    "locale": @json.to_json(self.locale),
    "basis": @json.to_json(self.evidence.source),
    "state": @json.to_json(self.evidence.state),
    "reason": nullable(self.evidence.reason),
    "expected": optional_json(self.evidence.expected),
    "actual": optional_json(self.evidence.actual),
  }
}
