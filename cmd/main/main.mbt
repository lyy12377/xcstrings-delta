///|
fn execute(args : Args) -> Unit raise @delta.InputError {
  let options : @delta.Options = { locales: args.tags, }
  let report = if args.files.length() == 1 {
    @delta.check(read(args.files[0], "head"), options)
  } else {
    @delta.diff(
      read(args.files[0], "base"),
      read(args.files[1], "head"),
      options,
    )
  }
  println(
    if args.json {
      @delta.render_json(report)
    } else {
      @delta.render_text(report)
    },
  )
  if report.blocks() {
    set_exit(1)
  }
}

///|
fn main {
  let args = Array::makei(argc(), argv)
  if args == ["--help"] || args == ["-h"] {
    println(usage)
  } else {
    execute(parse_args(args)) catch {
      @delta.Invalid(message) => {
        stderr(message)
        set_exit(2)
      }
    }
  }
}
