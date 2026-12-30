///|
/// Demonstrate a clean gate despite an outstanding translation gap.
fn main {
  let base =
    #|{"version":"1.0","sourceLanguage":"en","strings":{"save":{}}}
  let head =
    #|{"version":"1.1","sourceLanguage":"en","strings":{"save":{},"cancel":{}}}
  let options : @delta.Options = { locales: ["zh-Hans"], }
  try {
    let unchanged = @delta.diff(base, base, options)
    let changed = @delta.diff(base, head, options)
    println(@delta.render_text(unchanged))
    println(@delta.render_text(changed))
    guard! !unchanged.blocks() && changed.blocks()
    let coverage_base =
      #|{"version":"1.0","sourceLanguage":"en","strings":{"files.count":{"localizations":{"en":{"stringUnit":{"state":"translated","value":"%lld files"}},"zh-Hans":{"stringUnit":{"state":"translated","value":"%lld 个文件"}}}}}}
    let coverage_head = coverage_base.replace_all(
      old="%lld 个文件",
      new="%.2Q 个文件",
    )
    let strict = @delta.analyze_diff(
      coverage_base,
      coverage_head,
      options,
      fail_on_coverage_loss=true,
    )
    guard! strict.coverage.lost() == 1 && strict.blocks()
    println("coverage-loss: \{strict.coverage.lost()}")
  } catch {
    @delta.Invalid(message) => abort(message)
  }
}
