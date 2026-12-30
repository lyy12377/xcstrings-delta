///|
pub(all) struct CatalogAnalysis {
  change : String
  base_path : String?
  head_path : String?
  analysis : Analysis
}

///|
pub struct ProjectAnalysis {
  report : ProjectReport
  coverage : Coverage
  catalogs : Array[CatalogAnalysis]
  fail_on_coverage_loss : Bool
  key_candidate : Bool
}

///|
fn catalog_paths(a : CatalogAnalysis, b : CatalogAnalysis) -> Int32 {
  a.head_path
  .unwrap_or(a.base_path.unwrap_or(""))
  .lexical_compare(b.head_path.unwrap_or(b.base_path.unwrap_or("")))
}

///|
fn CatalogAnalysis::resource(self : CatalogAnalysis) -> String? {
  if self.change == "added" || self.change == "copied" || self.base_path is None {
    self.head_path
  } else {
    self.base_path
  }
}

///|
pub fn aggregate_analysis(
  mode : String,
  base : String?,
  head : String?,
  options : Options,
  catalogs : Array[CatalogAnalysis],
  fail_on_coverage_loss~ : Bool = false,
  key_candidate~ : Bool = false,
) -> ProjectAnalysis raise InputError {
  guard mode is ("project-check" | "git-diff" | "git-staged") else {
    raise Invalid("Unsupported project analysis mode")
  }
  guard mode != "project-check" || !fail_on_coverage_loss else {
    raise Invalid("coverage-loss policy requires a diff")
  }
  let sorted = catalogs.copy()
  sorted.sort_by(catalog_paths)
  let checks = []
  let catalog_mode = if mode == "project-check" { "check" } else { "diff" }
  for file in sorted {
    guard file.analysis.report.mode == catalog_mode else {
      raise Invalid("Mismatched project analysis mode")
    }
    guard file.analysis.fail_on_coverage_loss == fail_on_coverage_loss else {
      raise Invalid("Mismatched project coverage policy")
    }
    guard file.analysis.key_candidate == key_candidate else {
      raise Invalid("Mismatched project source policy")
    }
    for check in file.analysis.coverage.checks {
      checks.push({ ..check, resource: file.resource(), })
    }
  }
  let report = aggregate(
    mode,
    base,
    head,
    options,
    sorted.map(file => CatalogReport::{
      change: file.change,
      base_path: file.base_path,
      head_path: file.head_path,
      report: file.analysis.report,
    }),
  )
  {
    report,
    coverage: summarize_coverage(checks, mode != "project-check"),
    catalogs: sorted,
    fail_on_coverage_loss,
    key_candidate,
  }
}

///|
pub fn ProjectAnalysis::blocks(self : ProjectAnalysis) -> Bool {
  self.report.summary.blocking_errors > 0 ||
  (self.fail_on_coverage_loss && self.coverage.lost() > 0)
}

///|
fn[T : ToJson] optional_json(value : T?) -> Json {
  match value {
    Some(item) => @json.to_json(item)
    None => @json.null
  }
}

///|
pub impl ToJson for ArgumentSlot with fn to_json(self) -> Json {
  { "index": @json.to_json(self.index), "kind": @json.to_json(self.kind) }
}

///|
fn position(
  key : String,
  locale : String,
  path : Array[(String, String)],
) -> String {
  let parts = [
    "$.strings[" + quote(key) + "].localizations[" + quote(locale) + "]",
  ]
  for segment in path {
    parts.push(
      if segment.0 == "substitution" {
        ".substitutions[" + quote(segment.1) + "]"
      } else {
        ".variations[" + quote(segment.0) + "][" + quote(segment.1) + "]"
      },
    )
  }
  parts.push(".stringUnit.value")
  parts.join("")
}

///|
fn evidence_json(
  evidence : CheckEvidence,
  record : CoverageCheck,
  source_language : String,
) -> Json {
  {
    "state": @json.to_json(evidence.state),
    "reason": nullable(evidence.reason),
    "source": @json.to_json(evidence.source),
    "targetLocation": if evidence.state == "out_of_scope" {
      @json.null
    } else {
      @json.to_json(position(record.key, record.locale, record.path))
    },
    "sourceLocation": if evidence.source == "explicit" {
      @json.to_json(position(record.key, source_language, record.path))
    } else {
      @json.null
    },
    "expected": optional_json(evidence.expected),
    "actual": optional_json(evidence.actual),
  }
}

///|
fn side_json(side : CoverageSide) -> Json {
  {
    "applicable": @json.to_json(
      side.checked_pass + side.checked_fail + side.unverified,
    ),
    "checkedPass": @json.to_json(side.checked_pass),
    "checkedFail": @json.to_json(side.checked_fail),
    "unverified": @json.to_json(side.unverified),
    "outOfScope": @json.to_json(side.out_of_scope),
  }
}

///|
fn coverage_totals(coverage : Coverage) -> Map[String, Json] {
  {
    "base": match coverage.base {
      Some(side) => side_json(side)
      None => @json.null
    },
    "head": side_json(coverage.head),
    "transitions": @json.to_json(coverage.transitions),
  }
}

///|
fn coverage_json(
  coverage : Coverage,
  source : String,
  resource : String?,
) -> Json {
  let fields = coverage_totals(coverage)
  let records = coverage.checks.map(record => {
    let r : Json = {
      "resource": nullable(resource),
      "key": @json.to_json(record.key),
      "locale": @json.to_json(record.locale),
      "path": @json.to_json(record.path),
      "check": @json.to_json(record.check),
      "base": match record.base {
        Some(evidence) => evidence_json(evidence, record, source)
        None => @json.null
      },
      "head": evidence_json(record.head, record, source),
      "transition": @json.to_json(record.transition),
    }
    r
  })
  fields["checks"] = Json::array(records)
  Json::object(fields)
}

///|
fn decision(
  errors : Int32,
  coverage : Coverage,
  strict : Bool,
  resource : String?,
) -> Json {
  let blocking = if strict { coverage.lost() } else { 0 }
  let reasons = []
  if strict {
    for item in coverage.checks {
      if item.transition == "lost" {
        let reason : Json = {
          "resource": nullable(
            if item.resource is None {
              resource
            } else {
              item.resource
            },
          ),
          "key": @json.to_json(item.key),
          "locale": @json.to_json(item.locale),
          "path": @json.to_json(item.path),
          "check": @json.to_json(item.check),
          "reason": nullable(item.head.reason),
        }
        reasons.push(reason)
      }
    }
  }
  {
    "policy": @json.to_json(if strict { "coverage-loss" } else { "default" }),
    "legacyBlockingErrors": @json.to_json(errors),
    "coverageBlocking": @json.to_json(blocking),
    "blocking": @json.to_json(errors + blocking),
    "exitCode": @json.to_json(if errors + blocking > 0 { 1 } else { 0 }),
    "coverageReasons": Json::array(reasons),
  }
}

///|
fn analysis_json(self : Analysis, resource : String?) -> Json {
  guard @json.to_json(self.report) is Object(fields) else {
    abort("invalid report")
  }
  fields["schemaVersion"] = @json.to_json(2)
  fields["baseErrors"] = if self.report.mode == "diff" {
    let mut count = 0
    for issue in self.report.issues {
      if issue.severity == "error" && issue.status != "introduced" {
        count += 1
      }
    }
    @json.to_json(count)
  } else {
    @json.null
  }
  fields["rulesVersion"] = @json.to_json("argument_signature/1")
  fields["pluralDataVersion"] = @json.to_json("CLDR 46")
  fields["plurals"] = @json.to_json(self.plurals)
  fields["substitutions"] = @json.to_json(self.substitutions)
  fields["sourcePolicy"] = @json.to_json(
    if self.key_candidate {
      "key-candidate"
    } else {
      "explicit"
    },
  )
  fields["candidates"] = @json.to_json(self.candidates)
  fields["coverage"] = coverage_json(
    self.coverage,
    self.report.source_language,
    resource,
  )
  fields["decision"] = decision(
    self.report.summary.blocking_errors,
    self.coverage,
    self.fail_on_coverage_loss,
    resource,
  )
  Json::object(fields)
}

///|
pub fn Analysis::render_json(self : Analysis) -> String {
  analysis_json(self, None).stringify()
}

///|
pub fn ProjectAnalysis::render_json(self : ProjectAnalysis) -> String {
  guard @json.to_json(self.report) is Object(fields) else {
    abort("invalid project report")
  }
  fields["schemaVersion"] = @json.to_json(2)
  fields["rulesVersion"] = @json.to_json("argument_signature/1")
  fields["sourcePolicy"] = @json.to_json(
    if self.key_candidate {
      "key-candidate"
    } else {
      "explicit"
    },
  )
  fields["coverage"] = Json::object(coverage_totals(self.coverage))
  fields["decision"] = decision(
    self.report.summary.blocking_errors,
    self.coverage,
    self.fail_on_coverage_loss,
    None,
  )
  fields["catalogs"] = Json::array(
    self.catalogs.map(file => {
      "change": @json.to_json(file.change),
      "basePath": nullable(file.base_path),
      "headPath": nullable(file.head_path),
      "report": analysis_json(file.analysis, file.resource()),
    }),
  )
  Json::object(fields).stringify()
}

///|
fn coverage_text(
  legacy : String,
  errors : Int32,
  coverage : Coverage,
  strict : Bool,
) -> String {
  if !strict {
    return legacy
  }
  let lost = coverage.lost()
  let lines = [
    legacy,
    "Gate  legacy errors=\{errors}  coverage loss=\{lost}  blocking=\{errors + lost}",
  ]
  for item in coverage.checks {
    if item.transition == "lost" {
      let resource = if item.resource is Some(path) {
        quote(path) + " "
      } else {
        ""
      }
      lines.push(
        "lost \{resource}\{quote(item.locale)} \{quote(item.key)} \{@json.to_json(item.path).stringify()} \{item.check}: \{item.head.reason.unwrap_or("unverified")}",
      )
    }
  }
  lines.join("\n")
}

///|
pub fn Analysis::render_text(self : Analysis) -> String {
  coverage_text(
    render_text(self.report),
    self.report.summary.blocking_errors,
    self.coverage,
    self.fail_on_coverage_loss,
  )
}

///|
pub fn ProjectAnalysis::render_text(self : ProjectAnalysis) -> String {
  coverage_text(
    self.report.render(json=false),
    self.report.summary.blocking_errors,
    self.coverage,
    self.fail_on_coverage_loss,
  )
}
