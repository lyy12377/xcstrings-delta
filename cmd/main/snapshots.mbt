///|
/// Success payload is base NUL head NUL raw diff. No paths are passed back
/// to Git. Both sides are subsequently read by full immutable blob ID.
extern "js" fn snapshots(
  repo : String,
  base : String,
  head : String,
  merge : Bool,
  staged : Bool,
) -> String =
  #|(repo, base, head, merge, staged) => {
  #|  const {spawnSync} = process.getBuiltinModule('child_process')
  #|  function git(args, label, optional = false) {
  #|    const p = spawnSync('git', ['--no-optional-locks','--no-lazy-fetch','-C',repo,...args],
  #|      {windowsHide:true, maxBuffer:128*1024*1024})
  #|    if (p.error) throw Error('Git unavailable or failed: ' + p.error.code)
  #|    if (optional && p.status === 1) return null
  #|    if (p.status !== 0) throw Error('Git: ' + label + ' (exit ' + p.status + ')')
  #|    return new TextDecoder('utf-8',{fatal:true}).decode(p.stdout)
  #|  }
  #|  const resolve = (ref, side, optional=false) => git(
  #|    ['rev-parse','--verify','--quiet','--end-of-options',ref+'^{commit}'],
  #|    'invalid ' + side + ' ref ' + JSON.stringify(ref), optional)?.trim()
  #|  try {
  #|    git(['rev-parse','--git-dir'], 'cannot open repository')
  #|    const flags = ['diff','--raw','-z','--no-abbrev','--no-color','--no-relative',
  #|      '--no-ext-diff','--no-textconv','--ignore-submodules=none','-M','-C']
  #|    if (staged) {
  #|      base = resolve('HEAD','HEAD',true)
  #|      if (!base) {
  #|        const ref = git(['symbolic-ref','-q','HEAD'],'invalid HEAD').trim()
  #|        if (!ref.startsWith('refs/heads/') ||
  #|            git(['show-ref','--verify','--quiet',ref],'invalid HEAD',true) !== null)
  #|          throw Error('Git: invalid HEAD')
  #|      }
  #|      head = 'INDEX'
  #|      flags.push('--cached')
  #|      if (base) flags.push(base)
  #|    } else {
  #|      base = resolve(base,'base')
  #|      head = resolve(head,'head')
  #|      if (merge) base = git(['merge-base',base,head],'no merge base').trim()
  #|      flags.push(base,head)
  #|    }
  #|    return '+' + (base || 'EMPTY') + '\0' + head + '\0' + git([...flags,'--'],'diff failed')
  #|  } catch (e) { return '-' + e.message }
  #|}

///|
extern "js" fn blob(repo : String, id : String) -> String =
  #|(repo,id) => {
  #|  try {
  #|    const p = process.getBuiltinModule('child_process').spawnSync('git',
  #|      ['--no-optional-locks','--no-lazy-fetch','-C',repo,'cat-file','blob',id],
  #|      {windowsHide:true, maxBuffer:128*1024*1024})
  #|    if (p.status !== 0) return '-Git: cannot read blob ' + id
  #|    return '+' + new TextDecoder('utf-8',{fatal:true}).decode(p.stdout)
  #|  } catch (e) { return '-Cannot read UTF-8 blob: ' + e.code }
  #|}

///|
extern "js" fn list_files(root : String) -> String =
  #|root => {
  #|  try {
  #|    const fs = process.getBuiltinModule('fs')
  #|    const path = process.getBuiltinModule('path')
  #|    if (!fs.lstatSync(path.resolve(root)).isDirectory()) return '-Expected project directory (no symlinks)'
  #|    const todo = [''], paths = []
  #|    while (todo.length) {
  #|      const dir = todo.pop()
  #|      for (const entry of fs.readdirSync(path.join(root,dir),{withFileTypes:true})) {
  #|        if (entry.name.toLowerCase() === '.git' || entry.isSymbolicLink()) continue
  #|        const name = dir + entry.name
  #|        if (entry.isDirectory()) todo.push(name+'/')
  #|        else if (entry.isFile() && name.endsWith('.xcstrings')) paths.push(name)
  #|      }
  #|    }
  #|    return '+' + paths.sort().join('\0')
  #|  } catch (e) { return '-Cannot scan project: ' + e.code }
  #|}

///|
fn payload(result : String) -> String raise @delta.InputError {
  if result.has_prefix("-") {
    raise @delta.Invalid(result[1:].to_owned())
  }
  result[1:].to_owned()
}
