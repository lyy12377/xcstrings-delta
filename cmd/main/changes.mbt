///|
priv struct Change {
  change : String
  old : String?
  new_path : String?
  before : String
  after : String
}

///|
fn changes(fields : Array[String]) -> Array[Change] raise @delta.InputError {
  let result = []
  let mut i = 2
  while i < fields.length() - 1 {
    let header = fields[i].split(" ").map(v => v.to_owned()).to_array()
    guard header is [a, b, before, after, status] &&
      !status.is_empty() &&
      i + 2 < fields.length() else {
      raise @delta.Invalid("Malformed Git raw record")
    }
    let old = fields[i + 1]
    i += 2
    let code = status[0]
    let path = if code == 'R' || code == 'C' {
      guard i < fields.length() - 1 else {
        raise @delta.Invalid("Missing Git destination")
      }
      i += 1
      fields[i - 1]
    } else {
      old
    }
    let left = code != 'A' && code != 'C' && old.has_suffix(".xcstrings")
    let right = code != 'D' && path.has_suffix(".xcstrings")
    if !left && !right {
      continue
    }
    if code == 'U' {
      raise @delta.Invalid(
        "Unmerged catalog " + @json.to_json(path).stringify(),
      )
    }
    guard (
        code == 'A' || code == 'D' || code == 'M' || code == 'R' || code == 'C'
      ) &&
      (!left || a == ":100644" || a == ":100755") &&
      (!right || b == "100644" || b == "100755") else {
      raise @delta.Invalid(
        "Unsupported Git file type or status " + @json.to_json(path).stringify(),
      )
    }
    let change = if code == 'C' {
      "copied"
    } else if !left {
      "added"
    } else if !right {
      "deleted"
    } else if code == 'R' {
      "renamed"
    } else {
      "modified"
    }
    result.push(Change::{
      change,
      before,
      after,
      old: if code == 'A' {
        None
      } else {
        Some(old)
      },
      new_path: if code == 'D' {
        None
      } else {
        Some(path)
      },
    })
  }
  result
}

///|
fn inspect_change(
  repo : String,
  c : Change,
  options : @delta.Options,
  strict : Bool,
  key_candidate : Bool,
) -> @delta.CatalogAnalysis raise @delta.InputError {
  let analysis = try {
    match c.change {
      "added" | "copied" =>
        @delta.analyze_one_sided(
          payload(blob(repo, c.after)),
          options,
          deleted=false,
          fail_on_coverage_loss=strict,
          key_candidate~,
        )
      "deleted" =>
        @delta.analyze_one_sided(
          payload(blob(repo, c.before)),
          options,
          deleted=true,
          fail_on_coverage_loss=strict,
          key_candidate~,
        )
      _ =>
        @delta.analyze_diff(
          payload(blob(repo, c.before)),
          payload(blob(repo, c.after)),
          options,
          fail_on_coverage_loss=strict,
          key_candidate~,
        )
    }
  } catch {
    @delta.Invalid(m) =>
      raise @delta.Invalid(
        @json.to_json(c.old.unwrap_or("")).stringify() +
        " -> " +
        @json.to_json(c.new_path.unwrap_or("")).stringify() +
        ": " +
        m,
      )
  }
  { change: c.change, base_path: c.old, head_path: c.new_path, analysis, }
}
