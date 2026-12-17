import assert from 'node:assert/strict'
import { readFileSync } from 'node:fs'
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
