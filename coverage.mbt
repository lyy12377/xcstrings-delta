///|
pub struct ArgumentSlot {
  index : Int32
  kind : String
}

///|
pub struct CheckEvidence {
  state : String
  reason : String?
  source : String
  expected : Array[ArgumentSlot]?
  actual : Array[ArgumentSlot]?
}

///|
pub struct CoverageCheck {
  resource : String?
  key : String
  locale : String
  path : Array[(String, String)]
  check : String
  base : CheckEvidence?
  head : CheckEvidence
  transition : String
}

///|
pub struct CoverageSide {
  checked_pass : Int32
  checked_fail : Int32
  unverified : Int32
  out_of_scope : Int32
}

///|
pub struct Coverage {
  base : CoverageSide?
  head : CoverageSide
  transitions : Map[String, Int32]
  checks : Array[CoverageCheck]
}

///|
pub struct Analysis {
  report : Report
  coverage : Coverage
  plurals : Array[PluralGroup]
  substitutions : Array[SubstitutionFinding]
  candidates : Array[CandidateCheck]
  key_candidate : Bool
  fail_on_coverage_loss : Bool
}

///|
fn signature(args : Map[Int32, String]) -> Array[ArgumentSlot] {
  let slots = args
    .iter()
    .map(pair => ArgumentSlot::{ index: pair.0, kind: pair.1, })
    .to_array()
  slots.sort_by((a, b) => a.index.compare(b.index))
  slots
}

///|
fn executed(evidence : CheckEvidence?) -> Bool {
  evidence is Some(e) &&
  (e.state == "checked_pass" || e.state == "checked_fail")
}

///|
fn outside(catalog : Catalog?, loc : Location) -> CheckEvidence {
  {
    state: "out_of_scope",
    source: "unknown",
    reason: match catalog {
      None => Some("catalog absent")
      Some(c) => unavailable(c, loc)
    },
    expected: None,
    actual: None,
  }
}

///|
fn transition(base : CheckEvidence?, head : CheckEvidence) -> String {
  guard base is Some(before) else { return "current" }
  if head.state == "out_of_scope" {
    if head.reason == Some("stale") ||
      head.reason == Some("shouldTranslate=false") {
      return "excluded"
    }
    return "removed"
  }
  if before.state == "out_of_scope" {
    return if head.state == "unverified" { "new_unverified" } else { "added" }
  }
  match (executed(base), executed(Some(head))) {
    (true, false) => "lost"
    (false, true) => "gained"
    (true, true) => "still_checked"
    (false, false) => "still_unverified"
  }
}

///|
fn make_check(
  loc : Location,
  base : CheckEvidence?,
  head : CheckEvidence,
) -> CoverageCheck {
  {
    resource: None,
    locale: loc.locale,
    key: loc.key,
    path: loc.path,
    check: "argument_signature",
    base,
    head,
    transition: transition(base, head),
  }
}

///|
fn coverage(
  before : Map[Location, CheckEvidence],
  after : Map[Location, CheckEvidence],
  base : Catalog?,
  head : Catalog?,
  diff~ : Bool,
) -> Coverage {
  let checks = []
  for loc, evidence in after {
    let old_loc = { ..loc, side: "base", }
    let old = if diff {
      Some(before.get(old_loc).unwrap_or(outside(base, old_loc)))
    } else {
      None
    }
    checks.push(make_check(loc, old, evidence))
  }
  for loc, evidence in before {
    let new_loc = { ..loc, side: "head", }
    if !after.contains(new_loc) {
      checks.push(make_check(loc, Some(evidence), outside(head, new_loc)))
    }
  }
  checks.sort_by((a, b) => {
    compare_location(a.locale, b.locale, a.key, b.key, a.path, b.path)
  })
  summarize_coverage(checks, diff)
}

///|
fn empty_side() -> CoverageSide {
  { checked_pass: 0, checked_fail: 0, unverified: 0, out_of_scope: 0, }
}

///|
fn count_check(side : CoverageSide, state : String) -> CoverageSide {
  match state {
    "checked_pass" => { ..side, checked_pass: side.checked_pass + 1, }
    "checked_fail" => { ..side, checked_fail: side.checked_fail + 1, }
    "unverified" => { ..side, unverified: side.unverified + 1, }
    _ => { ..side, out_of_scope: side.out_of_scope + 1, }
  }
}

///|
fn summarize_coverage(checks : Array[CoverageCheck], diff : Bool) -> Coverage {
  let mut base = empty_side()
  let mut head = empty_side()
  let transitions : Map[String, Int32] = {
    "current": 0,
    "added": 0,
    "removed": 0,
    "excluded": 0,
    "new_unverified": 0,
    "lost": 0,
    "gained": 0,
    "still_checked": 0,
    "still_unverified": 0,
  }
  for item in checks {
    if item.base is Some(evidence) {
      base = count_check(base, evidence.state)
    }
    head = count_check(head, item.head.state)
    transitions[item.transition] = transitions[item.transition] + 1
  }
  { base: if diff { Some(base) } else { None }, head, transitions, checks, }
}

///|
pub fn Coverage::lost(self : Coverage) -> Int32 {
  self.transitions["lost"]
}

///|
pub fn Analysis::blocks(self : Analysis) -> Bool {
  self.report.blocks() ||
  (self.fail_on_coverage_loss && self.coverage.lost() > 0)
}
