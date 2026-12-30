import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { mkdtempSync, readFileSync, renameSync, rmSync, writeFileSync } from 'node:fs'
import { tmpdir } from 'node:os'
import { join } from 'node:path'

const cli = process.env.DELTA_CLI || '_build/js/debug/build/cmd/main/main.js'
const locale = ['--locale', 'zh-Hans']
const strict = ['--fail-on', 'coverage-loss']
const baseFile = 'fixtures/coverage/base.xcstrings'
const headFile = 'fixtures/coverage/head.xcstrings'
const base = JSON.parse(readFileSync(baseFile, 'utf8'))
const head = JSON.parse(readFileSync(headFile, 'utf8'))

function run(args, status, format = 'json-v2') {
  const result = spawnSync(process.execPath, [cli, ...args, ...locale, '--format', format], {
    encoding: 'utf8',
  })
  if (result.error) throw result.error
  assert.equal(result.status, status, args.join(' ') + '\n' + result.stderr + result.stdout)
  if (status === 2) {
    assert.equal(result.stdout, '')
    assert.ok(result.stderr)
    return result.stderr
  }
  assert.equal(result.stderr, '')
  if (format === 'text' || format === 'markdown') return result.stdout
  const report = JSON.parse(result.stdout)
  if (format === 'json-v2') {
    assert.equal(report.schemaVersion, 2)
    assert.equal(report.decision.exitCode, status)
  }
  return report
}

function diff(basePath, headPath, status, args = []) {
  return run(['diff', basePath, headPath, ...args], status)
}

const original = diff('fixtures/base.xcstrings', 'fixtures/head.xcstrings', 1)
assert.equal(original.summary.currentErrors, 3)
assert.equal(original.decision.legacyBlockingErrors, 2)
assert.equal(run(['check', 'fixtures/base.xcstrings'], 1).summary.currentErrors, 3)
const lost = diff(baseFile, headFile, 0)
assert.equal(lost.summary.currentErrors, 0)
assert.equal(lost.coverage.transitions.lost, 1)
assert.equal(lost.coverage.base.checkedPass, 1)
assert.equal(lost.coverage.head.unverified, 1)
assert.equal(lost.coverage.checks[0].key, 'files.count')
assert.equal(lost.coverage.checks[0].head.source, 'explicit')
assert.match(lost.coverage.checks[0].head.targetLocation, /zh-Hans/)
assert.equal(lost.coverage.checks[0].head.actual, null)
assert.equal(lost.decision.coverageBlocking, 0)
const rejected = diff(baseFile, headFile, 1, strict)
assert.equal(rejected.decision.coverageBlocking, 1)
assert.match(rejected.decision.coverageReasons[0].reason, /^target: /)
assert.match(run(['diff', baseFile, headFile, ...strict], 1, 'markdown'), /\*\*BLOCK\*\*.*coverage blocking 1/)
assert.match(run(['diff', baseFile, headFile], 0, 'markdown'), /\*\*PASS\*\*/)
assert.equal(diff(headFile, baseFile, 0, strict).coverage.transitions.gained, 1)
assert.equal(diff(baseFile, baseFile, 0, strict).coverage.transitions.still_checked, 1)
assert.match(run(['diff', baseFile, headFile, ...strict], 1, 'text'), /lost .*files\.count/)
assert.equal(run(['diff', baseFile, headFile], 0, 'text').startsWith('diff  current errors=0  blocking=0'), true)
assert.equal(run(['diff', baseFile, headFile], 0, 'json').schemaVersion, 1)
assert.match(run(['diff', baseFile, headFile, ...strict], 2, 'json'), /requires diff/)
assert.match(run(['check', headFile, ...strict], 2), /requires diff/)
assert.match(run(['diff', baseFile, headFile, '--fail-on', 'all'], 2), /coverage-loss/)
assert.match(run(['diff', baseFile, headFile, ...strict, ...strict], 2), /Duplicate/)
assert.equal(run(['check', headFile], 0).coverage.base, null)

const tmp = mkdtempSync(join(tmpdir(), 'delta-coverage-'))
function write(path, catalog) {
  writeFileSync(path, JSON.stringify(catalog, null, 2))
}
function git(...args) {
  const p = spawnSync('git', ['-C', tmp, ...args], { encoding: 'utf8' })
  if (p.error) throw p.error
  assert.equal(p.status, 0, p.stderr + p.stdout)
  return p.stdout.trim()
}
try {
  const file = join(tmp, 'catalog.xcstrings')
  const renamed = join(tmp, 'moved.xcstrings')
  const twin = join(tmp, 'twin.xcstrings')
  const bad = structuredClone(base)
  bad.strings['files.count'].localizations['zh-Hans'].stringUnit.value = '%@ 个文件'
  write(file, bad)
  assert.equal(diff(baseFile, file, 1).summary.blockingErrors, 1)
  assert.equal(diff(file, baseFile, 0).summary.statuses.resolved, 1)
  assert.equal(diff(file, headFile, 1, strict).summary.statuses.retired, 1)
  write(file, { ...base, strings: {} })
  const deleted = diff(baseFile, file, 0, strict)
  assert.equal(deleted.coverage.transitions.removed, 1)
  assert.equal(deleted.coverage.checks[0].head.reason, 'key removed')
  assert.equal(diff(file, headFile, 0, strict).coverage.transitions.new_unverified, 1)

  const excluded = structuredClone(base)
  excluded.strings['files.count'].shouldTranslate = false
  write(file, excluded)
  assert.equal(diff(baseFile, file, 0, strict).coverage.transitions.excluded, 1)
  writeFileSync(file, '{')
  assert.match(diff(baseFile, file, 2, strict), /head .*invalid JSON/)
  assert.match(diff(file, baseFile, 2), /base .*invalid JSON/)
  assert.match(run(['diff', baseFile, file, ...strict], 2, 'markdown'), /head .*invalid JSON/)

  const optIn = ['--source-policy', 'key-candidate']
  const untrustedKey = '<img src=https://unsafe.example/>|\\*_[x]\n# injected'
  write(file, { ...base, strings: {
    [untrustedKey]: {},
    '%lld files': { localizations: { 'zh-Hans': { stringUnit: { value: '%@', state: 'translated' } } } },
  } })
  const candidates = run(['check', file, ...optIn], 1)
  assert.equal(candidates.summary.currentErrors, 1)
  assert.equal(candidates.candidates[0].state, 'checked_fail')
  assert.equal(candidates.coverage.head.unverified, 1)
  const markdown = run(['check', file, ...optIn], 1, 'markdown')
  assert.match(markdown, /key candidate \(head\) checked_fail/)
  assert.match(markdown, /&#60;img/)
  assert.match(markdown, /&#124;/)
  assert.ok(!markdown.includes('<img') && !markdown.includes('https://unsafe') && !markdown.includes('\n# injected'))
  assert.match(run(['check', file, ...optIn], 2, 'json'), /requires json-v2 or markdown/)
  const dirCandidates = run(['check', '--project', tmp, ...optIn], 1)
  assert.equal(dirCandidates.sourcePolicy, 'key-candidate')
  assert.equal(dirCandidates.catalogs[0].report.candidates.length, 1)

  // Force Git to recognize the move by keeping plentiful unchanged context.
  const withContext = (catalog, name) => ({
    ...catalog,
    strings: {
      ...catalog.strings,
      ...Object.fromEntries(Array.from({ length: 24 }, (_, i) => [
        name + i, base.strings['files.count'],
      ])),
    },
  })
  git('init', '-q')
  git('config', 'user.name', 'Coverage Test')
  git('config', 'user.email', 'coverage@example.invalid')
  write(file, withContext(base, 'source'))
  write(twin, withContext(head, 'twin'))
  git('add', '.')
  git('commit', '-qm', 'base')
  renameSync(file, renamed)
  write(renamed, withContext(head, 'source'))
  write(twin, withContext(base, 'twin'))
  git('add', '-A')
  const state = git('status', '--short')
  const tree = git('write-tree')
  const project = run(['diff', '--repo', tmp, '--staged', ...strict], 1)
  assert.match(run(['diff', '--repo', tmp, '--staged', ...strict, ...optIn], 1, 'markdown'), /coverage blocking 1/)
  assert.equal(git('status', '--short'), state)
  assert.equal(git('write-tree'), tree)
  assert.equal(project.coverage.transitions.lost, 1)
  assert.equal(project.coverage.transitions.gained, 1)
  assert.equal(project.decision.coverageBlocking, 1)
  assert.equal(project.decision.coverageReasons[0].resource, 'catalog.xcstrings')
  assert.equal(project.catalogs[0].change, 'renamed')
  assert.equal(project.catalogs[0].headPath, 'moved.xcstrings')
  assert.equal(project.catalogs[0].report.coverage.transitions.lost, 1)
  assert.equal(project.catalogs[1].report.coverage.transitions.gained, 1)
  assert.equal(run(['diff', '--repo', tmp, '--staged'], 0).coverage.transitions.lost, 1)
  git('commit', '-qm', 'head')
  assert.equal(run(['diff', '--repo', tmp, '--base', 'HEAD^', ...strict], 1).coverage.transitions.lost, 1)
  const directory = run(['check', '--project', tmp], 0)
  assert.equal(directory.coverage.head.unverified, 1)
  assert.equal(directory.coverage.base, null)
  assert.equal(directory.catalogs[0].report.coverage.checks[0].resource, 'moved.xcstrings')
  assert.match(run(['check', '--project', tmp, ...strict], 2), /requires diff/)
  git('rm', '-q', 'moved.xcstrings')
  write(join(tmp, 'fresh.xcstrings'), head)
  git('add', 'fresh.xcstrings')
  const oneSided = run(['diff', '--repo', tmp, '--staged', ...strict], 0)
  assert.equal(oneSided.coverage.transitions.lost, 0)
  assert.equal(oneSided.coverage.transitions.removed, 25)
  assert.equal(oneSided.coverage.transitions.new_unverified, 1)
  assert.equal(oneSided.catalogs.find(item => item.change === 'deleted').report.coverage.checks[0].head.reason, 'catalog absent')
} finally {
  rmSync(tmp, { recursive: true, force: true })
}
console.log('PASS coverage transitions, legacy compatibility, strict exit codes, directory and Git aggregation')
