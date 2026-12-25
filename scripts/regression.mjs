// Optional online check, independent of the offline CI suite.
// Supply a local directory of <name>-<side>.xcstrings to disable networking.
import { spawnSync } from 'node:child_process'
import assert from 'node:assert/strict'
import { readFileSync, writeFileSync, mkdtempSync, rmSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'
import { createHash } from 'node:crypto'

const { pairs, rule } = JSON.parse(readFileSync(new URL('pairs.json', import.meta.url), 'utf8'))
const cli = process.env.DELTA_CLI || '_build/js/debug/build/cmd/main/main.js'
const save = process.argv[2] === '--save'
const cache = save ? undefined : process.argv[2]
const destination = save ? process.argv[3] : undefined
if (save) assert.ok(destination, 'Use --save DIR with an existing empty directory')
const dir = cache || mkdtempSync(join(tmpdir(), 'xcstrings-'))

function inspect(files, tag) {
  const args = [files.length === 1 ? 'check' : 'diff', ...files, '--locale', tag, '--format', 'json']
  const p = spawnSync(process.execPath, [cli, ...args], {encoding: 'utf8', maxBuffer: 16 * 1024 ** 2})
  if (p.error) throw p.error
  assert.ok([0, 1].includes(p.status), p.stderr)
  assert.equal(p.stderr, '')
  return JSON.parse(p.stdout).issues.filter(i => i.rule === rule)
}

try {
  for (const pair of pairs) {
    const files = []
    for (const side of ['base','head']) {
      const file = join(dir, pair.name + '-' + side + '.xcstrings')
      if (!cache) {
        const res = await fetch(pair[side], {signal: AbortSignal.timeout(60000)})
        assert.ok(res.ok, pair.name + ' HTTP ' + res.status)
        writeFileSync(file, new Uint8Array(await res.arrayBuffer()))
      }
      if (save) writeFileSync(join(destination, pair.name + '-' + side + '.xcstrings'),
        readFileSync(file), {flag:'wx'})
      console.log(pair.name, side, createHash('sha256').update(readFileSync(file)).digest('hex'))
      files.push(file)
    }
    for (const {locale, expected} of pair.tests) {
      const diff = inspect(files, locale)
      const actual = {
        base: inspect([files[0]], locale).length,
        head: inspect([files[1]], locale).length,
        introduced: 0, existing: 0, resolved: 0, retired: 0
      }
      for (const issue of diff) actual[issue.status]++
      assert.deepEqual(actual, expected)
      console.log('PASS', pair.name, locale, JSON.stringify(actual))
    }
  }
} finally {
  if (!cache) rmSync(dir, {recursive: true, force: true})
}
