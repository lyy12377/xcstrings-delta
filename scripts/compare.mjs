// Optional offline comparison. Use trusted local debug builds from the same toolchain.
import assert from 'node:assert/strict'
import {readFileSync, writeFileSync, mkdtempSync, rmSync, copyFileSync} from 'node:fs'
import {join, resolve} from 'node:path'
import {tmpdir, cpus, release} from 'node:os'
import {pathToFileURL} from 'node:url'
import {spawnSync,execFileSync} from 'node:child_process'
import {createHash} from 'node:crypto'
const [cache, old] = process.argv.slice(2)
assert.ok(cache && old, 'node scripts/compare.mjs CACHE V1_DEBUG_JS')
const builds = [resolve(old),resolve('_build/js/debug/build/cmd/main/main.js')]
const {pairs} = JSON.parse(readFileSync(new URL('pairs.json',import.meta.url)))
const runs = 5
const median = a=>a.toSorted((x,y)=>x-y)[Math.floor(a.length/2)]
function cli(build,args) {
  const start = performance.now()
  const r = spawnSync(process.execPath,[build,...args,'--format','json'],{encoding:'utf8',maxBuffer:32*1024**2})
  const ms = performance.now()-start
  assert.ok([0,1].includes(r.status),r.stderr || String(r.error))
  const report = JSON.parse(r.stdout)
  assert.equal(r.status,Number(report.summary.blockingErrors>0))
  return {report,ms}
}
function leaves(record,path=[],out=new Map()) {
  if (record?.stringUnit) out.set(JSON.stringify(path),record.stringUnit.value)
  for (const type of ['plural','device'])
    for (const [key,value] of Object.entries(record?.variations?.[type]||{}))
      leaves(value,[...path,[type,key]],out)
  for (const [key,value] of Object.entries(record?.substitutions||{}))
    leaves(value,[...path,['substitution',key]],out)
  return out
}
function corpus(doc,locale) {
  const targets=new Set(), eligible=new Map()
  for (const [key,row] of Object.entries(doc.strings)) {
    if (row.shouldTranslate===false || row.extractionState==='stale') continue
    const src=leaves(row.localizations?.[doc.sourceLanguage])
    for (const [path,value] of leaves(row.localizations?.[locale])) {
      const id=JSON.stringify([key,JSON.parse(path)])
      targets.add(id)
      if (value.trim() && src.get(path)?.trim()) eligible.set(id,[src.get(path),value])
    }
  }
  return {targets,eligible}
}
const rows=[], inputs=[], hashes={}
for (const pair of pairs) for (const side of ['base','head']) {
  const name=pair.name+'-'+side
  const file=resolve(cache,name+'.xcstrings')
  const bytes=readFileSync(file)
  hashes[name]=createHash('sha256').update(bytes).digest('hex')
  const doc=JSON.parse(bytes)
  for (const {locale} of pair.tests) {
    const {targets,eligible}=corpus(doc,locale)
    rows.push({name,file,locale,targets,eligible})
    for (const strings of eligible.values()) inputs.push(...strings)
  }
}
function measure(build) {
  const issues=new Set(), reasons={}, stats=[]
  let total=0
  for (const {name,file,locale,targets,eligible} of rows) {
    const {report,ms}=cli(build,['check',file,'--locale',locale])
    total+=ms
    const skipped=new Set()
    for (const s of report.skips) {
      reasons[s.reason]=(reasons[s.reason]||0)+1
      if (!s.reason.includes('variation') && s.reason!=='no recognized string unit')
        skipped.add(JSON.stringify([s.key,s.path]))
    }
    for (const id of skipped) assert.ok(targets.has(id))
    for (const id of targets) assert.ok(eligible.has(id) || skipped.has(id))
    for (const i of report.issues)
      issues.add(JSON.stringify([name,locale,i.rule,i.key,i.path,i.argIndex]))
    stats.push([name,locale,targets.size,eligible.size,targets.size-skipped.size,skipped.size])
  }
  const counts={}
  for (const id of issues) {
    const rule=JSON.parse(id)[2]
    counts[rule]=(counts[rule]||0)+1
  }
  return {total,reasons,stats,counts,issues}
}
const tmp=mkdtempSync(join(tmpdir(),'delta-bench-'))
try {
  // Expose the actual debug scanner in a temporary copy, excluding CLI startup.
  const scanners=[]
  for (const [i,file] of builds.entries()) {
    const code=readFileSync(file,'utf8')
    const fn=code.match(/function (\w+internal6format4scan)\(/)?.[1]
    const cut=code.lastIndexOf('\n(() => {')
    assert.ok(fn && cut>code.indexOf(fn),'Expected MoonBit 20261207 debug output')
    const mod=join(tmp,i+'.mjs')
    writeFileSync(mod,code.slice(0,cut)+'\nexport { '+fn+' as scan }\n')
    scanners.push((await import(pathToFileURL(mod))).scan)
  }
  const scanTimes=[[],[]]
  for (let n=-3;n<9;n++) for (const [i,scan] of scanners.entries()) {
    const start=performance.now()
    for (let k=0;k<100;k++) for (const s of inputs) scan(s)
    if (n>=0) scanTimes[i].push((performance.now()-start)/100)
  }
  const env={...process.env,GIT_CONFIG_NOSYSTEM:'1',GIT_CONFIG_GLOBAL:join(tmp,'empty')}
  for (const k in env) if (/^GIT_(DIR|WORK_TREE|INDEX_FILE|COMMON_DIR|OBJECT_DIRECTORY|ALTERNATE_OBJECT_DIRECTORIES|CONFIG_COUNT)$/i.test(k)) delete env[k]
  const git=(...args)=>execFileSync('git',args,{cwd:tmp,env,encoding:'utf8'}).trim()
  git('init','-q')
  git('config','user.email','delta@example.invalid')
  git('config','user.name','Delta Test')
  git('config','core.autocrlf','false')
  for (const side of ['base','head']) {
    for (const {name} of pairs) copyFileSync(join(cache,name+'-'+side+'.xcstrings'),join(tmp,name+'.xcstrings'))
    git('add','--',...pairs.map(p=>p.name+'.xcstrings'))
    git('commit','-qm',side)
  }
  const times=[[],[]], results=[], gitTimes=[]
  for (let r=0;r<runs;r++) {
    for (const i of r%2?[1,0]:[0,1]) {
      const {total,...data}=measure(builds[i])
      if (r) assert.deepEqual(data,results[i])
      results[i]=data
      times[i].push(total)
    }
    const {report,ms}=cli(builds[1],['diff','--base','HEAD^','--repo',tmp,'--locale','zh-Hans','--locale','zh-HK','--locale','ko'])
    assert.equal(report.catalogs.length,pairs.length)
    gitTimes.push(ms)
  }
  const [a,b]=results
  const sum=(res,k)=>res.stats.reduce((n,row)=>n+row[k],0)
  console.log(JSON.stringify({
    machine:[process.platform,release(),cpus()[0].model,process.version],hashes,strings:inputs.length,
    versions:results.map(({stats,reasons,counts},i)=>({
      stats,reasons,counts,totals:[2,3,4,5].map(k=>sum(results[i],k)),
      scanMs:median(scanTimes[i]),checkMs:median(times[i]),scanTimes:scanTimes[i],times:times[i]
    })),
    added:[...b.issues.difference(a.issues)],removed:[...a.issues.difference(b.issues)],
    gitMs:median(gitTimes),gitTimes
  },null,2))
} finally { rmSync(tmp,{recursive:true,force:true,maxRetries:3}) }
