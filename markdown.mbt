///|
/// Escape data inserted into Markdown text, headings and table cells.
fn markdown_cell(value : String) -> String {
  let text = StringBuilder()
  for char in quote(value) {
    if char.to_int() == 96 ||
      char
      is ('&'
      | '<'
      | '>'
      | '|'
      | '\\'
      | '*'
      | '_'
      | '['
      | ']'
      | '~'
      | '!'
      | '#'
      | ':'
      | '.'
      | '/'
      | '@'
      | '('
      | ')'
      | '"') {
      text.write_string("&#\{char.to_int()};")
    } else {
      text.write_char(char)
    }
  }
  text.to_string()
}

///|
fn markdown_decision(
  errors : Int32,
  coverage : Coverage,
  strict : Bool,
) -> String {
  let coverage_blocking = if strict { coverage.lost() } else { 0 }
  let result = if errors + coverage_blocking > 0 { "BLOCK" } else { "PASS" }
  "**\{result}** · legacy blocking \{errors} · coverage blocking \{coverage_blocking} · lost \{coverage.lost()} · gained \{coverage.transitions["gained"]}"
}

///|
fn markdown_location(
  locale : String,
  key : String,
  path : Array[(String, String)],
) -> String {
  "\{markdown_cell(locale)} · \{markdown_cell(key)} · \{markdown_cell(@json.to_json(path).stringify())}"
}

///|
fn catalog_markdown(self : Analysis, heading : String) -> String {
  let lines = [
    heading,
    "",
    markdown_decision(
      self.report.summary.blocking_errors,
      self.coverage,
      self.fail_on_coverage_loss,
    ),
  ]
  if !self.report.issues.is_empty() {
    lines.push("\n| Finding | Location | Detail |\n| --- | --- | --- |")
    for issue in self.report.issues {
      let loc = markdown_location(issue.locale, issue.key, issue.path)
      let detail = if issue.reason is Some(reason) {
        issue.message + " (" + reason + ")"
      } else {
        issue.message
      }
      lines.push(
        "| \{issue.status} \{issue.severity} \{markdown_cell(issue.rule)} | \{loc} | \{markdown_cell(detail)} |",
      )
    }
  }
  for record in self.coverage.checks {
    if record.transition is ("lost" | "gained" | "new_unverified") {
      let loc = markdown_location(record.locale, record.key, record.path)
      let reason = record.head.reason.unwrap_or(record.head.state)
      lines.push(
        "\n- \{record.transition} · \{loc} · \{markdown_cell(reason)}",
      )
    }
  }
  for group in self.plurals {
    let loc = markdown_location(group.locale, group.key, group.path)
    if group.missing_other {
      lines.push("\n- plural missing other · \{loc}")
    }
    for name in group.missing {
      lines.push("\n- plural missing \{markdown_cell(name)} · \{loc}")
    }
    for name in group.extra {
      lines.push("\n- plural extra \{markdown_cell(name)} · \{loc}")
    }
  }
  for finding in self.substitutions {
    if finding.severity == "warning" && finding.side == "head" {
      let loc = markdown_location(finding.locale, finding.key, finding.path)
      lines.push(
        "\n- \{markdown_cell(finding.rule)} · \{loc} · \{markdown_cell(finding.name)} · \{markdown_cell(finding.reason)}",
      )
    }
  }
  for candidate in self.candidates {
    let loc = markdown_location(candidate.locale, candidate.key, [])
    lines.push(
      "\n- key candidate (\{candidate.side}) \{candidate.evidence.state} · \{loc}",
    )
  }
  lines.join("\n")
}

///|
pub fn Analysis::render_markdown(self : Analysis) -> String {
  catalog_markdown(self, "# XCStrings Delta")
}

///|
pub fn ProjectAnalysis::render_markdown(self : ProjectAnalysis) -> String {
  let lines = [
    "# XCStrings Delta · project",
    "",
    markdown_decision(
      self.report.summary.blocking_errors,
      self.coverage,
      self.fail_on_coverage_loss,
    ),
  ]
  for file in self.catalogs {
    let path = markdown_cell(
      file.head_path.unwrap_or(file.base_path.unwrap_or("")),
    )
    lines.push("\n" + catalog_markdown(file.analysis, "## " + path))
  }
  lines.join("\n")
}
