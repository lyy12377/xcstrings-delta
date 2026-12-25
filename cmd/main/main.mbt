///|
fn execute(args : Args) -> Unit raise @delta.InputError {
  let options : @delta.Options = { locales: args.tags, }
  let project : @delta.ProjectReport = match args.mode {
    Single(files) => {
      let r = if files.length() == 1 {
        @delta.check(read(files[0], "head"), options)
      } else {
        @delta.diff(read(files[0], "base"), read(files[1], "head"), options)
      }
      println(
        if args.json {
          @delta.render_json(r)
        } else {
          @delta.render_text(r)
        },
      )
      if r.blocks() {
        set_exit(1)
      }
      return
    }
    Directory(root) => {
      let reports = []
      for part in payload(list_files(root)).split("\u0000") {
        let name = part.to_owned()
        if name.is_empty() {
          continue
        }
        let report = @delta.check(read(root + "/" + name, "head"), options) catch {
          @delta.Invalid(m) =>
            raise @delta.Invalid(@json.to_json(name).stringify() + ": " + m)
        }
        reports.push(@delta.CatalogReport::{
          change: "checked",
          base_path: None,
          head_path: Some(name),
          report,
        })
      }
      @delta.aggregate("project-check", None, None, options, reports)
    }
    Git(repo, base, head, merge, staged) => {
      let fields = payload(snapshots(repo, base, head, merge, staged))
        .split("\u0000")
        .map(v => v.to_owned())
        .to_array()
      guard fields.length() >= 3 && fields.last() == Some("") else {
        raise @delta.Invalid("Incomplete Git output")
      }
      let reports = []
      for c in changes(fields) {
        reports.push(inspect_change(repo, c, options))
      }
      @delta.aggregate(
        if staged {
          "git-staged"
        } else {
          "git-diff"
        },
        Some(fields[0]),
        Some(fields[1]),
        options,
        reports,
      )
    }
  }
  println(project.render(json=args.json))
  if project.summary.blocking_errors > 0 {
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
