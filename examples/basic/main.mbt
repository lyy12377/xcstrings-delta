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
  } catch {
    @delta.Invalid(message) => abort(message)
  }
}
