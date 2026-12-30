import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { readFile } from 'node:fs/promises'
import { createServer } from 'node:http'
import { fileURLToPath } from 'node:url'
import { chromium } from 'playwright-core'
import { review } from '../_build/studio/analysis.mjs'
import { cases } from '../_build/studio/cases.mjs'

const root = fileURLToPath(new URL('../', import.meta.url))
const type = {
  html: 'text/html', js: 'text/javascript', mjs: 'text/javascript', css: 'text/css',
}
const server = createServer(async (request, response) => {
  const path = request.url === '/' ? '/index.html' : request.url
  if (!/^\/[a-z-]+\.(html|js|mjs|css)$/.test(path)) {
    response.writeHead(404).end()
    return
  }
  try {
    const contents = await readFile(new URL('../_build/studio' + path, import.meta.url))
    response.writeHead(200, { 'Content-Type': type[path.split('.').pop()] + '; charset=utf-8' }).end(contents)
  } catch {
    response.writeHead(404).end()
  }
})

function cli(base, head, strict, exit, format = 'json-v2') {
  const result = spawnSync(process.execPath, [
    '_build/js/debug/build/cmd/main/main.js', 'diff', base, head, '--locale', 'zh-Hans',
    '--format', format, ...(strict ? ['--fail-on', 'coverage-loss'] : []),
  ], { cwd: root, encoding: 'utf8' })
  if (result.error) throw result.error
  assert.equal(result.status, exit, result.stderr || result.stdout)
  assert.equal(result.stderr, '')
  return format === 'json-v2' ? JSON.parse(result.stdout) : result.stdout
}

const original = cli('fixtures/base.xcstrings', 'fixtures/head.xcstrings', false, 1)
const defaultCoverage = cli('fixtures/coverage/base.xcstrings', 'fixtures/coverage/head.xcstrings', false, 0)
const strictCoverage = cli('fixtures/coverage/base.xcstrings', 'fixtures/coverage/head.xcstrings', true, 1)
assert.deepEqual(JSON.parse(JSON.parse(review(cases.errors.base, cases.errors.head, 'zh-Hans', false)).json), original)
assert.deepEqual(JSON.parse(JSON.parse(review(cases.coverage.base, cases.coverage.head, 'zh-Hans', true)).json), strictCoverage)

await new Promise((resolve, reject) => server.listen(0, '127.0.0.1', resolve).once('error', reject))
let browser
try {
  const channel = process.env.DELTA_BROWSER || 'chrome'
  browser = await chromium.launch({ channel, headless: true })
  const page = await browser.newPage({ viewport: { width: 1440, height: 900 }, acceptDownloads: true })
  const errors = []
  const requests = []
  page.on('pageerror', failure => errors.push(failure.message))
  page.on('request', request => requests.push(request.url()))
  const origin = 'http://127.0.0.1:' + server.address().port
  await page.goto(origin)
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '阻断')
  assert.equal(await page.locator('#error-count').textContent(), '3 → 3')
  assert.equal(await page.locator('#blocking-count').textContent(), '2')
  await page.getByRole('button', { name: /files.count/ }).first().press('Enter')
  assert.match(await page.locator('#head-value').textContent(), /%@/)
  assert.match(await page.locator('#evidence').textContent(), /Expected %lld, found %@/)
  const editor = page.locator('#head-text')
  const fixedOriginal = JSON.parse(cases.errors.head)
  fixedOriginal.strings['files.count'].localizations['zh-Hans'].stringUnit.value = '%lld 个文件'
  await editor.fill(JSON.stringify(fixedOriginal, null, 2))
  await page.locator('#analyze').click()
  await page.waitForFunction(() => document.querySelector('#blocking-count').textContent === '1')

  await page.locator('#example').selectOption('coverage')
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '通过')
  assert.equal(await page.locator('#lost-count').textContent(), '1')
  assert.equal(await page.locator('#error-count').textContent(), '0 → 0')
  async function download() {
    const pending = page.waitForEvent('download')
    await page.locator('#export').click()
    const file = await pending
    return JSON.parse(await readFile(await file.path(), 'utf8'))
  }
  assert.deepEqual(await download(), defaultCoverage)
  await page.locator('#strict').check()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '阻断')
  assert.match(await page.locator('#evidence').textContent(), /严格策略阻断/)
  assert.deepEqual(await download(), strictCoverage)
  const markdownDownload = page.waitForEvent('download')
  await page.locator('#export-md').click()
  const markdownFile = await markdownDownload
  assert.equal(await readFile(await markdownFile.path(), 'utf8'),
    cli('fixtures/coverage/base.xcstrings', 'fixtures/coverage/head.xcstrings', true, 1, 'markdown'))
  await page.getByRole('button', { name: '定位到 Head 文案' }).click()
  assert.equal(await editor.evaluate(node => node.value.slice(node.selectionStart, node.selectionEnd)), '"%.2Q 个文件"')

  await editor.fill(cases.coverage.base)
  assert.equal(await page.locator('#export').isDisabled(), true)
  await page.locator('#analyze').click()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '通过')
  assert.equal(await page.locator('#lost-count').textContent(), '0')
  assert.equal(await page.locator('#gained-count').textContent(), '0')
  await page.locator('#undo').click()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '阻断')
  await editor.fill('{')
  await page.locator('#analyze').click()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '无法生成报告')
  assert.match(await page.getByRole('alert').textContent(), /head .*invalid JSON/)
  assert.equal(await page.locator('#export').isDisabled(), true)
  await page.locator('#reset').click()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '阻断')

  await page.locator('#base-file').setInputFiles({ name: '中文 base.xcstrings', mimeType: 'application/json',
    buffer: Buffer.from(cases.coverage.base) })
  await page.waitForFunction(() => document.querySelector('#base-name').textContent === '中文 base.xcstrings' &&
    document.querySelector('#gate').textContent === '阻断')
  await page.locator('#head-file').setInputFiles({ name: 'head file.xcstrings', mimeType: 'application/json',
    buffer: Buffer.from(cases.coverage.head) })
  await page.waitForFunction(() => document.querySelector('#head-name').textContent === 'head file.xcstrings' &&
    document.querySelector('#gate').textContent === '阻断')
  assert.deepEqual(await download(), strictCoverage)
  await page.locator('#locale').fill('ko')
  await page.locator('#locale').press('Tab')
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '通过')
  assert.deepEqual((await download()).locales, ['ko'])
  await page.locator('#head-file').setInputFiles({ name: 'bad.xcstrings', mimeType: 'application/json',
    buffer: Buffer.from([255, 254]) })
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '文件读取失败')
  assert.match(await page.getByRole('alert').textContent(), /Head.*UTF-8/)
  await page.locator('#reset').click()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '阻断')

  await page.locator('#example').selectOption('plurals')
  await page.waitForFunction(() => document.querySelector('#plural-sample')?.value === 'few')
  assert.match(await page.locator('#evidence').textContent(), /缺少分支：few/)
  assert.equal(await page.locator('#head-value').textContent(), '无文案')
  await page.locator('#plural-sample').selectOption('many')
  assert.match(await page.locator('#head-value').textContent(), /файлов/)
  await editor.fill(cases.plurals.base)
  await page.locator('#analyze').click()
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '通过')
  assert.deepEqual((await download()).plurals[0].missing, [])
  await page.locator('#example').selectOption('coverage')
  await page.waitForFunction(() => document.querySelector('#gate').textContent === '阻断')

  await page.setViewportSize({ width: 375, height: 812 })
  assert.equal(await page.evaluate(() => document.documentElement.scrollWidth <= innerWidth), true)
  const localeBox = await page.locator('#locale').boundingBox()
  const policyBox = await page.locator('#strict').boundingBox()
  assert.ok(localeBox.x + localeBox.width < policyBox.x, 'Locale and policy controls must not overlap')
  await page.locator('#filter').selectOption('gained')
  assert.equal(await page.locator('#finding-count').textContent(), '0 条结果')
  assert.deepEqual(errors, [])
  assert.ok(requests.length && requests.every(url => url.startsWith(origin + '/')))
  console.log('PASS Studio browser, CLI parity, files, keyboard selection, edit, reset, JSON export, narrow layout')
} finally {
  await browser?.close()
  await new Promise(resolve => server.close(resolve))
}
