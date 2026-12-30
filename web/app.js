import { cases } from './cases.mjs'

const get = id => document.getElementById(id)
const headText = get('head-text')
const locale = get('locale')
const strict = get('strict')
const filter = get('filter')
const results = get('findings')
const error = get('error')

const files = {
  base: { text: '', name: '', generation: 0, pending: false, error: '' },
  head: { text: '', name: '', generation: 0, pending: false, error: '' },
}
let currentExample = 'errors'
let worker
let report
let exportedJson
let entries = []
let activeEntry

const statuses = {
  introduced: '新增问题', existing: '延续问题', resolved: '已修复', retired: '退出比较',
  lost: '失去检查', gained: '恢复检查', new_unverified: '新增未验证',
  still_checked: '持续检查', still_unverified: '仍未验证', removed: '已移除',
  excluded: '已排除', added: '新增检查',
}
const states = {
  checked_pass: '检查通过', checked_fail: '检查失败', unverified: '未验证', out_of_scope: '范围外',
}

function element(tag, text, className) {
  const node = document.createElement(tag)
  if (text != null) node.textContent = text
  if (className) node.className = className
  return node
}

function parse(text) {
  try {
    return JSON.parse(text)
  } catch {
    return null
  }
}

function refreshLocales() {
  const tags = new Set()
  const sources = new Set()
  for (const text of [files.base.text, headText.value]) {
    const parsed = parse(text)
    if (typeof parsed?.sourceLanguage === 'string') sources.add(parsed.sourceLanguage)
    for (const item of Object.values(parsed?.strings ?? {})) {
      for (const tag of Object.keys(item?.localizations ?? {})) tags.add(tag)
    }
  }
  const choices = [...tags].filter(tag => !sources.has(tag)).sort()
  get('locales').replaceChildren(...choices.map(tag => {
    const option = document.createElement('option')
    option.value = tag
    return option
  }))
  return { choices, sources }
}

function showGate(title, state, detail = '') {
  get('decision').dataset.state = state
  get('gate').textContent = title
  get('gate-detail').textContent = detail
}

function showError(message) {
  error.hidden = !message
  error.textContent = message
}

function stop() {
  worker?.terminate()
  worker = undefined
  get('cancel').hidden = true
}

function invalidate(title, state = '', message = '') {
  stop()
  report = undefined
  exportedJson = undefined
  entries = []
  activeEntry = undefined
  get('export').disabled = true
  for (const id of ['error-count', 'blocking-count', 'lost-count', 'gained-count']) {
    get(id).textContent = '—'
  }
  showGate(title, state)
  showError(message)
  drawFindings()
}

function run() {
  const readError = files.base.error || files.head.error
  if (readError) {
    invalidate('文件读取失败', 'error', readError)
    return
  }
  if (files.base.pending || files.head.pending) {
    invalidate('正在读取文件')
    return
  }
  invalidate('分析中')
  const job = new Worker('./worker.js', { type: 'module' })
  worker = job
  get('cancel').hidden = false
  job.onmessage = ({ data }) => {
    if (worker !== job) return
    stop()
    if (data.error) {
      invalidate('分析失败', 'error', data.error)
      return
    }
    const result = parse(data.json)
    if (result?.schemaVersion !== 2) {
      invalidate('无法生成报告', 'error', result?.inputError || '分析器未返回有效报告。')
      return
    }
    report = result
    exportedJson = data.json
    renderReport()
  }
  job.onerror = () => {
    if (worker === job) invalidate('分析失败', 'error', '分析器无法加载。请从本地静态服务打开构建后的 Studio。')
  }
  job.postMessage({ base: files.base.text, head: headText.value, locale: locale.value, strict: strict.checked })
}

function setExample(name) {
  currentExample = name
  const sample = cases[name]
  for (const side of ['base', 'head']) {
    Object.assign(files[side], {
      text: sample[side],
      name: side + '.xcstrings',
      generation: files[side].generation + 1,
      pending: false,
      error: '',
    })
    get(side + '-file').value = ''
    get(side + '-name').textContent = files[side].name
  }
  get('example').value = name
  headText.value = sample.head
  get('undo').disabled = true
  locale.value = 'zh-Hans'
  filter.value = 'attention'
  refreshLocales()
  run()
}

function prioritize(entry) {
  if (entry.blocking) return 0
  if (entry.status === 'lost' || entry.status === 'new_unverified') return 1
  if (entry.status === 'introduced') return 2
  return 3
}

function renderReport() {
  const { decision, coverage, summary } = report
  const fail = Boolean(decision.exitCode)
  showGate(fail ? '阻断' : '通过', fail ? 'fail' : 'pass',
    '旧规则 ' + decision.legacyBlockingErrors + ' · 覆盖 ' + decision.coverageBlocking)
  get('error-count').textContent = report.baseErrors + ' → ' + summary.currentErrors
  get('blocking-count').textContent = decision.blocking
  get('lost-count').textContent = coverage.transitions.lost
  get('gained-count').textContent = coverage.transitions.gained
  get('export').disabled = false
  const identity = ({ key, locale, path }) => JSON.stringify([key, locale, path])
  const checksByLocation = new Map(coverage.checks.map(check => [identity(check), check]))
  entries = [
    ...report.issues.map(issue => ({
      ...issue, type: 'issue', blocking: issue.severity === 'error' && issue.status === 'introduced',
      check: checksByLocation.get(identity(issue)),
    })),
    ...coverage.checks.map(check => ({
      ...check, type: 'coverage', status: check.transition,
      blocking: check.transition === 'lost' && decision.policy === 'coverage-loss',
    })),
  ].sort((a, b) => prioritize(a) - prioritize(b))
  drawFindings()
}

function matches(entry, view) {
  switch (view) {
    case 'all': return true
    case 'blocking': return entry.blocking
    case 'errors': return entry.type === 'issue' && entry.severity === 'error' &&
      ['introduced', 'existing', 'current'].includes(entry.status)
    case 'lost': case 'gained': return entry.status === view
    default: return entry.blocking || ['introduced', 'lost', 'gained', 'new_unverified'].includes(entry.status)
  }
}

function drawFindings() {
  const visible = entries.filter(entry => matches(entry, filter.value))
  if (!visible.includes(activeEntry)) activeEntry = visible[0]
  results.replaceChildren(...visible.map((entry, index) => {
    const button = element('button', null, 'entry')
    button.type = 'button'
    button.dataset.index = index
    button.setAttribute('aria-current', String(entry === activeEntry))
    button.append(element('strong', entry.key || '空键'), element('span',
      [entry.locale, statuses[entry.status], entry.rule || entry.check].join(' · ')))
    button.addEventListener('click', () => {
      activeEntry = entry
      for (const item of results.querySelectorAll('button')) {
        item.setAttribute('aria-current', String(item === button))
      }
      drawDetail()
    })
    const row = element('li')
    row.append(button)
    return row
  }))
  get('finding-count').textContent = report ? visible.length + ' 条结果' : ''
  drawDetail()
}

function stringUnit(data, language, key, path) {
  const object = (obj, field) => obj && Object.hasOwn(obj, field) ? obj[field] : undefined
  let node = object(object(object(object(data, 'strings'), key), 'localizations'), language)
  for (const [kind, name] of path) {
    node = kind === 'substitution'
      ? object(object(node, 'substitutions'), name)
      : object(object(object(node, 'variations'), kind), name)
  }
  const value = object(object(node, 'stringUnit'), 'value')
  return typeof value === 'string' ? value : undefined
}

function showValue(node, value) {
  node.replaceChildren()
  if (value == null) {
    node.textContent = '无文案'
    return
  }
  const chunks = value.split(/(%[^%\s]+|%%)/u)
  chunks.forEach((chunk, index) => node.append(index % 2 ? element('mark', chunk) : document.createTextNode(chunk)))
}

function signature(slots) {
  return slots == null ? '未验证' : slots.map(({ index, kind }) => '#' + index + ' %' + kind).join(' · ') || '无参数'
}

function drawDetail() {
  const entry = activeEntry
  const evidence = get('evidence')
  evidence.replaceChildren()
  get('detail-title').textContent = entry?.key || '文案差异'
  get('detail-path').textContent = entry ? entry.locale + ' · ' +
    (entry.path.length ? JSON.stringify(entry.path) : '主串') : ''
  if (!entry) {
    for (const side of ['base', 'head']) get(side + '-value').textContent = '—'
    evidence.append(element('p', report ? '当前筛选下没有结果。' : '分析完成后显示依据。', 'muted'))
    return
  }
  const snapshots = { base: files.base.text, head: headText.value }
  const values = {}
  for (const side of ['base', 'head']) {
    values[side] = stringUnit(parse(snapshots[side]), entry.locale, entry.key, entry.path)
    showValue(get(side + '-value'), values[side])
  }
  const list = element('dl')
  function add(title, value) {
    if (value == null) return
    list.append(element('dt', title), element('dd', value))
  }
  add('结果', statuses[entry.status])
  if (entry.type === 'issue') {
    add('规则', entry.rule)
    add('诊断', entry.message)
    if (entry.argIndex != null) add('参数 #' + entry.argIndex, '预期 ' + (entry.expected ?? '—') + ' · 实际 ' + (entry.actual ?? '—'))
    add('退出比较原因', entry.reason)
  }
  const check = entry.type === 'issue' ? entry.check : entry
  for (const side of ['base', 'head']) {
    const result = check?.[side]
    if (!result) continue
    const heading = side === 'base' ? 'Base' : 'Head'
    add(heading + ' 参数检查', states[result.state] + (result.reason ? ' · ' + result.reason : ''))
    add(heading + ' 显式源位置', result.sourceLocation)
    add(heading + ' 目标签名', signature(result.actual))
  }
  if (entry.blocking && entry.status === 'lost') add('门禁原因', '严格策略阻断此处失去的参数检查。')
  evidence.append(list)

  // When the JSON string literal occurs once, the editor can select it directly.
  const literal = values.head == null ? '' : JSON.stringify(values.head)
  const offset = literal ? headText.value.indexOf(literal) : -1
  if (offset >= 0 && headText.value.indexOf(literal, offset + literal.length) === -1) {
    const jump = element('button', '定位到 Head 文案')
    jump.type = 'button'
    jump.addEventListener('click', () => {
      headText.focus()
      headText.setSelectionRange(offset, offset + literal.length)
    })
    evidence.append(jump)
  }
}

async function loadFile(side, file) {
  if (!file) return
  const source = files[side]
  const generation = ++source.generation
  source.pending = true
  source.error = ''
  get(side + '-name').textContent = file.name
  invalidate('正在读取文件')
  try {
    if (file.size > 32 * 1024 * 1024) throw new Error('文件超过 32 MiB。')
    const text = new TextDecoder('utf-8', { fatal: true }).decode(await file.arrayBuffer())
    if (source.generation !== generation) return
    Object.assign(source, { text, name: file.name, pending: false })
    get('example').value = 'local'
    if (side === 'head') {
      headText.value = text
      get('undo').disabled = true
    }
    const { choices, sources } = refreshLocales()
    if (choices.length && (!choices.includes(locale.value) || sources.has(locale.value))) {
      locale.value = choices[0]
    }
    run()
  } catch (failure) {
    if (source.generation !== generation) return
    source.pending = false
    source.error = (side === 'base' ? 'Base' : 'Head') + '：' +
      (failure instanceof TypeError ? '文件不是有效的 UTF-8。' : failure.message || '读取失败。')
    run()
  }
}

get('example').addEventListener('change', event => setExample(event.target.value))
for (const side of ['base', 'head']) {
  get(side + '-file').addEventListener('change', event => loadFile(side, event.target.files[0]))
}
get('analyze').addEventListener('click', run)
get('cancel').addEventListener('click', () => invalidate('已取消'))
get('reset').addEventListener('click', () => setExample(currentExample))
get('undo').addEventListener('click', () => {
  headText.value = files.head.text
  get('undo').disabled = true
  refreshLocales()
  run()
})
headText.addEventListener('input', () => {
  get('undo').disabled = headText.value === files.head.text
  invalidate('Head 已修改', '', '')
})
locale.addEventListener('change', run)
strict.addEventListener('change', run)
filter.addEventListener('change', drawFindings)
for (const button of document.querySelectorAll('.metric-filter')) {
  button.addEventListener('click', () => {
    filter.value = button.dataset.filter
    drawFindings()
  })
}
get('export').addEventListener('click', () => {
  if (!exportedJson) return
  const link = document.createElement('a')
  const url = URL.createObjectURL(new Blob([exportedJson + '\n'], { type: 'application/json' }))
  link.href = url
  link.download = 'xcstrings-delta.json'
  link.click()
  setTimeout(() => URL.revokeObjectURL(url), 1000)
})

setExample('errors')
