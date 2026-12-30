import { spawnSync } from 'node:child_process'
import { copyFileSync, mkdirSync, readFileSync, writeFileSync } from 'node:fs'
import { fileURLToPath } from 'node:url'

const root = fileURLToPath(new URL('../', import.meta.url))
const build = spawnSync('moon', ['build', 'web/core', '--target', 'js', '--release'], {
  cwd: root,
  stdio: 'inherit',
})
if (build.error) throw build.error
if (build.status !== 0) process.exit(build.status ?? 1)

const output = new URL('../_build/studio/', import.meta.url)
mkdirSync(output, { recursive: true })
for (const name of ['index.html', 'app.js', 'style.css', 'worker.js']) {
  copyFileSync(new URL(name, import.meta.url), new URL(name, output))
}
copyFileSync(new URL('../_build/js/release/build/web/core/core.js', import.meta.url),
  new URL('analysis.mjs', output))
const sample = dir => Object.fromEntries(['base', 'head'].map(side => [
  side, readFileSync(new URL(dir + side + '.xcstrings', import.meta.url), 'utf8'),
]))
const cases = {
  errors: sample('../fixtures/'),
  coverage: sample('../fixtures/coverage/'),
  plurals: sample('../fixtures/plurals/'),
}
writeFileSync(new URL('cases.mjs', output), 'export const cases = ' + JSON.stringify(cases) + '\n')
console.log('Studio built at ' + fileURLToPath(output))
