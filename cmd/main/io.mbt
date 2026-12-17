///|
extern "js" fn argc() -> Int32 =
  #|() => process.argv.length - 2

///|
extern "js" fn argv(i : Int32) -> String =
  #|i => process.argv[i + 2]

///|
/// The first character tags success. No exception or input text crosses on failure.
extern "js" fn read_utf8(path : String) -> String =
  #|path => {
  #|  try {
  #|    const bytes = process.getBuiltinModule('fs').readFileSync(path)
  #|    return '+' + new TextDecoder('utf-8', {fatal:true}).decode(bytes)
  #|  } catch (e) { return '-' + (e.code || 'read failed') }
  #|}

///|
extern "js" fn set_exit(code : Int32) -> Unit =
  #|code => { process.exitCode = code }

///|
extern "js" fn stderr(text : String) -> Unit =
  #|text => console.error(text)

///|
fn read(path : String, side : String) -> String raise @delta.InputError {
  let result = read_utf8(path)
  if result.has_prefix("-") {
    raise @delta.Invalid("\{side} $: cannot read UTF-8 file (\{result[1:]})")
  }
  result[1:].to_owned()
}
