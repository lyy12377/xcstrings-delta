import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { pathToFileURL } from 'node:url'

const minimum = [1n, 0n, 0n]
const numeral = '(0|[1-9][0-9]*)'
const identifier = '[0-9A-Za-z-]+'
const version = new RegExp(
  '^v?' + [numeral, numeral, numeral].join('\\.') +
  '(?:-(' + identifier + '(?:\\.' + identifier + ')*))?' +
  '(?:\\+' + identifier + '(?:\\.' + identifier + ')*)?$',
)

export function checkCompiler(output) {
  const lines = output.split(/\r?\n/).filter(line => /^\s*moonc(?:\s|$)/.test(line))
  const detail = lines.join('\n') || output.trim()
  if (lines.length !== 1) throw new Error('Expected one moonc version line\n' + detail)
  const match = version.exec(lines[0].trim().split(/\s+/)[1] ?? '')
  if (!match) throw new Error('Unrecognized moonc version\n' + detail)
  const [, major, minor, patch, prerelease] = match
  if (prerelease?.split('.').some(part => /^0[0-9]+$/.test(part))) {
    throw new Error('Invalid moonc prerelease identifier\n' + detail)
  }
  const actual = [major, minor, patch].map(BigInt)
  const difference = actual.findIndex((part, index) => part !== minimum[index])
  // MoonBit labels release candidates rcN. Compare N numerically.
  const candidate = /^rc(0|[1-9][0-9]*)$/.exec(prerelease ?? '')
  const accepted = difference >= 0
    ? actual[difference] > minimum[difference]
    : !prerelease || (candidate && BigInt(candidate[1]) >= 3n)
  if (!accepted) throw new Error('Requires moonc 1.0.0-rc3 or newer\n' + detail)
  return lines[0]
}

if (process.argv[1] && import.meta.url === pathToFileURL(process.argv[1]).href) {
  for (const value of ['v1.0.0-rc3', 'v1.0.0-rc3+59b6157b9', '1.0.0-rc10', '1.0.0', '1.2.0+build', '2.0.0', '1.1.0-rc1']) {
    assert.match(checkCompiler('moon 0.1.20800101\nmoonc ' + value), /^moonc /)
  }
  for (const value of ['1.0.0-rc2', '1.0.0-rc02', '1.0.0-beta', '0.99.99', 'garbled']) {
    assert.throws(() => checkCompiler('moon 0.1.20800101\nmoonc ' + value))
  }
  assert.throws(() => checkCompiler('moon 0.1.20800101\nmoonrun 1.0.0'))
  const result = spawnSync('moon', ['version', '--all'], { encoding: 'utf8' })
  if (result.error) throw result.error
  if (result.status !== 0) throw new Error(result.stderr || 'moon version --all failed')
  console.log(checkCompiler(result.stdout))
}
