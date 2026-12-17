///|
/// Compact schema v1 JSON, without a trailing newline.
pub fn render_json(report : Report) -> String {
  @json.to_json(report).stringify()
}

///|
/// Human-readable output. Quote user-controlled labels and omit translations.
pub fn render_text(report : Report) -> String {
  let c = report.summary
  let lines = [
    "\{report.mode}  current errors=\{c.current_errors}  blocking=\{c.blocking_errors}",
  ]
  for tag in report.locales {
    let counts = c.by_locale[tag]
    lines.push(
      "  \{quote(tag)}  errors=\{counts.current_errors}  blocking=\{counts.blocking_errors}",
    )
  }
  for i in report.issues {
    let arg = if i.arg_index is Some(n) { " #\{n}" } else { "" }
    let state = if i.rule == "review_state" {
      if i.actual is Some(name) {
        " " + quote(name)
      } else {
        " (absent)"
      }
    } else {
      ""
    }
    let detail = if i.reason is Some(r) { " (\{r})" } else { "" }
    lines.push(
      "\{i.status} \{i.severity} \{quote(i.locale)} \{quote(i.key)} \{@json.to_json(i.path).stringify()} \{i.rule}\{arg}  \{i.message}\{state}\{detail}",
    )
  }
  if report.partial {
    lines.push("Partial coverage: \{report.skips.length()} skipped checks")
    for s in report.skips {
      lines.push(
        "skip \{s.side} \{quote(s.locale)} \{quote(s.key)} \{@json.to_json(s.path).stringify()} \{s.reason}",
      )
    }
  }
  lines.join("\n")
}
