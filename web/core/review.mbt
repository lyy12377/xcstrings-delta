///|
/// Browser bridge. Validation and decisions are identical to the CLI's.
#export_name("review")
pub fn review(
  base : String,
  head : String,
  locale : String,
  strict : Bool,
) -> String {
  try {
    let analysis = @delta.analyze_diff(
      base,
      head,
      { locales: [locale], },
      fail_on_coverage_loss=strict,
    )
    let result : Json = {
      "json": @json.to_json(analysis.render_json()),
      "markdown": @json.to_json(analysis.render_markdown()),
    }
    result.stringify()
  } catch {
    @delta.Invalid(message) => {
      let result : Json = { "inputError": @json.to_json(message) }
      result.stringify()
    }
  }
}
