import assert from 'node:assert/strict'
import { readFileSync, mkdtempSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { spawnSync } from 'node:child_process'

const cli = process.env.DELTA_CLI || '_build/js/debug/build/cmd/main/main.js'
function run(args, code) {
  const p = spawnSync(process.execPath, [cli, ...args], {encoding:'utf8'})
  if (p.error) throw p.error
  assert.equal(p.status, code, args.join(' ') + '\n' + p.stderr + '\n' + p.stdout)
  if (code === 2) {
    assert.equal(p.stdout, '')
    assert.ok(p.stderr.trim())
    return p.stderr
  }
  assert.equal(p.stderr, '')
  return p.stdout
}

const spec = JSON.parse(readFileSync('fixtures/expected.json','utf8'))
function args(c) {
  return [c.mode, ...c.files.map(f => 'fixtures/' + f), ...c.locales.flatMap(l => ['--locale',l]), '--format','json']
}
for (const c of spec.cases) {
  const raw = run(args(c), c.exitCode)
  assert.equal(run(args(c), c.exitCode), raw)
  const report = JSON.parse(raw)
  assert.equal(report.schemaVersion, 1)
  assert.equal(report.mode, c.mode)
  assert.deepEqual(report.locales, c.locales)
  assert.equal(report.partial, c.partial)
  assert.deepEqual(report.skips, [])
  assert.equal(report.summary.currentErrors, c.currentErrors)
  assert.equal(report.summary.blockingErrors, c.blockingErrors)
  assert.equal(report.issues.length, c.issues.length)
  c.issues.forEach((expected, i) => {
    for (const [k,v] of Object.entries(expected)) assert.deepEqual(report.issues[i][k], v, k)
  })
  console.log(c.mode, ...c.files, 'blocking', c.blockingErrors, 'exit', c.exitCode)
}
run(args(spec.invalidInput), spec.invalidInput.exitCode)
assert.match(run(['--help'], 0), /--locale/)
const file = 'fixtures/head.xcstrings'
for (const bad of [
  [], ['update'], ['check'], ['check', file, '--locale'],
  ['diff', file, '--locale', 'ko'], ['check', file, '--locale', 'en'],
  ['check', file, '--locale', '  '], ['check', file, '--locale', '--format', 'text'],
  ['check', file, '--locale', 'ko', '--format', 'yaml'],
  ['check', file, '--locale', 'ko', '--format', 'text', '--format', 'json'],
  ['check', file, '--locale', 'ko', '--unknown']
]) run(bad, 2)

const tmp = mkdtempSync(join(tmpdir(), 'delta-'))
try {
  const f = join(tmp, '翻译 目录.xcstrings')
  const check = ['check', f, '--locale', 'fr']
  const diff = ['diff', file, f, '--locale', 'fr', '--format', 'json']
  const json = [...check, '--format', 'json']
  assert.match(run(diff, 2), /head .*UTF-8/)
  writeFileSync(f, Buffer.from([0xff, 0xfe]))
  assert.match(run(json, 2), /UTF-8/)
  writeFileSync(f, '{invalid')
  assert.match(run(['diff', f, file, '--locale', 'fr'], 2), /base .*JSON/)
  const save = (strings, sourceLanguage='en') =>
    writeFileSync(f, JSON.stringify({version:'1.1', sourceLanguage, strings}))
  save({}, 'de')
  assert.match(run(diff, 2), /head .*sourceLanguage/)
  save({x:{localizations:{fr:{stringUnit:{value:42}}}}})
  assert.match(run(json, 2), /head .*stringUnit.value/)
  let branch = {}
  for (let i=0; i<35; ++i) branch = {substitutions:{x:branch}}
  save({x:{localizations:{fr:branch}}})
  assert.match(run(check, 2), /depth/)
  writeFileSync(f, '['.repeat(10000) + ']'.repeat(10000))
  assert.match(run(check, 2), /head .*expected object|head .*JSON/)
  const unit = value => ({stringUnit:{value, state:'translated'}})
  const records = value => ({
    ...unit('private text %#@files@'),
    substitutions:{'a.b/🙂':{argNum:1, formatSpecifier:'lld', variations:{
      plural:{other:{variations:{device:{iphone:unit(value)}}}}
    }}}
  })
  save({'x.y/\n"🙂':{localizations:{en:records('%lld'),fr:records('%@')}}})
  const raw = run(json, 1)
  assert.ok(!raw.includes('private text'))
  const result = JSON.parse(raw)
  assert.equal(result.partial, true)
  assert.equal(result.issues.length, 1)
  assert.equal(result.issues[0].argIndex, 1)
  assert.deepEqual(result.issues[0].path, [['substitution','a.b/🙂'],['plural','other'],['device','iphone']])
  assert.match(run(check, 1), /Partial coverage/)
  save({x:{localizations:{fr:unit(' ')}}})
  assert.match(run(check, 0), /empty_value/)
  save({})
  const clean = run([...json, '--locale','fr','--locale','de-DE'], 0)
  assert.deepEqual(JSON.parse(clean).locales, ['de-DE','fr'])
  writeFileSync(f, '\uFEFF{"strings":{},"sourceLanguage":"en","version":"1.1"}')
  assert.equal(run([...json,'--locale','de-DE'],0), clean)
  console.log('PASS invalid inputs, UTF-8, nested paths, warnings, ordering and streams')
} finally {
  rmSync(tmp, {recursive:true, force:true})
}
