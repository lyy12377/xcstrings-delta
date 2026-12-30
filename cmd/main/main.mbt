///|
fn execute(args : Args) -> Unit raise @delta.InputError {
  let options : @delta.Options = { locales: args.tags, }
  let project : @delta.ProjectAnalysis = match args.mode {
    Single(files) => {
      let r = if files.length() == 1 {
        @delta.analyze(
          read(files[0], "head"),
          options,
          key_candidate=args.key_candidate,
        )
      } else {
        @delta.analyze_diff(
          read(files[0], "base"),
          read(files[1], "head"),
          options,
          fail_on_coverage_loss=args.strict,
          key_candidate=args.key_candidate,
        )
      }
      println(
        match args.format {
          "json" => @delta.render_json(r.report)
          "json-v2" => r.render_json()
          "markdown" => r.render_markdown()
          _ => r.render_text()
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
        let analysis = @delta.analyze(
          read(root + "/" + name, "head"),
          options,
          key_candidate=args.key_candidate,
        ) catch {
          @delta.Invalid(m) =>
            raise @delta.Invalid(@json.to_json(name).stringify() + ": " + m)
        }
        reports.push(@delta.CatalogAnalysis::{
          change: "checked",
          base_path: None,
          head_path: Some(name),
          analysis,
        })
      }
      @delta.aggregate_analysis(
        "project-check",
        None,
        None,
        options,
        reports,
        key_candidate=args.key_candidate,
      )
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
        reports.push(
          inspect_change(repo, c, options, args.strict, args.key_candidate),
        )
      }
      @delta.aggregate_analysis(
        if staged {
          "git-staged"
        } else {
          "git-diff"
        },
        Some(fields[0]),
        Some(fields[1]),
        options,
        reports,
        fail_on_coverage_loss=args.strict,
        key_candidate=args.key_candidate,
      )
    }
  }
  println(
    match args.format {
      "json" => project.report.render(json=true)
      "json-v2" => project.render_json()
      "markdown" => project.render_markdown()
      _ => project.render_text()
    },
  )
  if project.blocks() {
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
