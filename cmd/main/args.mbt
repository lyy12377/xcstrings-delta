///|
let usage =
  #|XCStrings Delta 0.1.0
  #|  check FILE --locale TAG [--locale TAG ...] [--format text|json]
  #|  diff BASE HEAD --locale TAG [--locale TAG ...] [--format text|json]
  #|Exit 0 pass, 1 blocking errors, 2 invalid input. Requires Node 22.3+.

///|
priv struct Args {
  files : Array[String]
  tags : Array[String]
  json : Bool
}

///|
fn parse_args(args : Array[String]) -> Args raise @delta.InputError {
  guard args.length() > 0 && (args[0] == "check" || args[0] == "diff") else {
    raise @delta.Invalid(usage)
  }
  let files = []
  let tags = []
  let mut format = None
  let mut i = 1
  while i < args.length() {
    let arg = args[i]
    i += 1
    if arg == "--locale" || arg == "--format" {
      guard i < args.length() && !args[i].has_prefix("-") else {
        raise @delta.Invalid("Missing value for \{arg}")
      }
      let value = args[i]
      i += 1
      if arg == "--locale" {
        tags.push(value)
      } else {
        guard format is None && (value == "json" || value == "text") else {
          raise @delta.Invalid("Expected one --format text|json")
        }
        format = Some(value)
      }
    } else if arg.has_prefix("-") {
      raise @delta.Invalid("Unknown option")
    } else {
      files.push(arg)
    }
  }
  guard files.length() == (if args[0] == "check" { 1 } else { 2 }) &&
    !tags.is_empty() else {
    raise @delta.Invalid(usage)
  }
  { files, tags, json: format == Some("json"), }
}
