///|
let usage =
  #|XCStrings Delta
  #|  check FILE | check --project DIR
  #|  diff BASE HEAD
  #|  diff --base REF [--head REF] [--merge-base] [--repo DIR]
  #|  diff --staged [--repo DIR]
  #|All modes require --locale TAG [--locale TAG ...] [--format text|json|json-v2|markdown]
  #|Diff with text, json-v2 or markdown may add --fail-on coverage-loss.
  #|Use --source-policy key-candidate with json-v2 or markdown to report candidate keys.
  #|Exit 0 pass, 1 blocking errors, 2 invalid input. Requires Node 22.3+.

///|
priv enum Mode {
  Single(Array[String])
  Directory(String)
  Git(String, String, String, Bool, Bool)
}

///|
priv struct Args {
  mode : Mode
  tags : Array[String]
  format : String
  strict : Bool
  key_candidate : Bool
}

///|
fn parse_args(args : Array[String]) -> Args raise @delta.InputError {
  guard args.length() > 0 && (args[0] == "check" || args[0] == "diff") else {
    raise @delta.Invalid(usage)
  }
  let files = []
  let tags = []
  let opts : Map[String, String] = Map([])
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    i += 1
    guard !opts.contains(arg) else { raise @delta.Invalid("Duplicate \{arg}") }
    match arg {
      "--staged" | "--merge-base" => opts[arg] = "true"
      "--base"
      | "--head"
      | "--repo"
      | "--project"
      | "--locale"
      | "--format"
      | "--source-policy"
      | "--fail-on" => {
        guard i < args.length() &&
          !args[i].has_prefix("-") &&
          !args[i].is_empty() else {
          raise @delta.Invalid("Missing value for \{arg}")
        }
        let value = args[i]
        i += 1
        if arg == "--locale" {
          tags.push(value)
        } else {
          opts[arg] = value
        }
      }
      _ => {
        guard !arg.has_prefix("-") else {
          raise @delta.Invalid("Unknown option")
        }
        files.push(arg)
      }
    }
  }
  guard !tags.is_empty() else {
    raise @delta.Invalid("Supply --locale TAG\n" + usage)
  }
  let format = opts.remove_and_get("--format").unwrap_or("text")
  guard format is ("text" | "json" | "json-v2" | "markdown") else {
    raise @delta.Invalid("Expected --format text|json|json-v2|markdown")
  }
  let check = args[0] == "check"
  let source_policy = opts.remove_and_get("--source-policy")
  guard source_policy is None || source_policy == Some("key-candidate") else {
    raise @delta.Invalid("Expected --source-policy key-candidate")
  }
  let key_candidate = source_policy is Some(_)
  if key_candidate && !(format is ("json-v2" | "markdown")) {
    raise @delta.Invalid(
      "--source-policy key-candidate requires json-v2 or markdown",
    )
  }
  let fail_on = opts.remove_and_get("--fail-on")
  guard fail_on is None || fail_on == Some("coverage-loss") else {
    raise @delta.Invalid("Expected --fail-on coverage-loss")
  }
  let strict = fail_on is Some(_)
  if strict && (check || format == "json") {
    raise @delta.Invalid(
      "--fail-on coverage-loss requires diff with text, json-v2 or markdown",
    )
  }
  let staged = opts.contains("--staged")
  let merge = opts.contains("--merge-base")
  let mode : Mode = if !files.is_empty() {
    guard opts.is_empty() && files.length() == (if check { 1 } else { 2 }) else {
      raise @delta.Invalid(
        "Expected file arguments alone, without Git or project options\n" +
        usage,
      )
    }
    Single(files)
  } else if check {
    guard opts.get("--project") is Some(dir) && opts.length() == 1 else {
      raise @delta.Invalid("Expected check FILE or check --project DIR")
    }
    Directory(dir)
  } else {
    guard !opts.contains("--project") &&
      (if staged {
        !opts.contains("--base") && !opts.contains("--head") && !merge
      } else {
        opts.contains("--base")
      }) else {
      raise @delta.Invalid(
        "Use either --staged or --base REF [--head REF] [--merge-base]",
      )
    }
    Git(
      opts.get("--repo").unwrap_or("."),
      opts.get("--base").unwrap_or(""),
      opts.get("--head").unwrap_or("HEAD"),
      merge,
      staged,
    )
  }
  { mode, tags, format, strict, key_candidate, }
}
