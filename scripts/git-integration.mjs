import assert from 'node:assert/strict'
import { spawnSync } from 'node:child_process'
import { join, resolve, dirname } from 'node:path'
import { tmpdir } from 'node:os'
import { mkdtempSync, mkdirSync, writeFileSync, readFileSync, renameSync, rmSync,
  readdirSync, symlinkSync } from 'node:fs'

const cli = resolve(process.env.DELTA_CLI || '_build/js/debug/build/cmd/main/main.js')
const dir = mkdtempSync(join(tmpdir(), 'delta git 中文 '))
const repo = join(dir,'repo')
const env = {...process.env, GIT_CONFIG_NOSYSTEM:'1', GIT_CONFIG_GLOBAL:join(dir,'empty')}
for (const k of Object.keys(env)) if (/^GIT_(DIR|WORK_TREE|INDEX_FILE|COMMON_DIR|OBJECT_DIRECTORY|CONFIG_COUNT|ALTERNATE_OBJECT_DIRECTORIES)$/i.test(k)) delete env[k]
let calls = 0
function git(...args) {
  const r = spawnSync('git',args,{cwd:repo,env, encoding:'utf8'})
  assert.equal(r.status,0,r.stderr || String(r.error))
  return r.stdout.trim()
}
function run(args, code=0, cwd=repo, vars=env) {
  const r = spawnSync(process.execPath,[cli,...args,'--locale','fr','--format','json'],{cwd,env:vars,encoding:'utf8'})
  calls++
  assert.equal(r.status,code,args.join(' ')+'\n'+(r.stderr || r.stdout || r.error))
  if (code === 2) {
    assert.equal(r.stdout,'')
    assert.ok(r.stderr.trim())
    return r.stderr
  }
  assert.equal(r.stderr,'')
  const p = JSON.parse(r.stdout)
  assert.equal(p.kind,'project')
  assert.equal(p.schemaVersion,1)
  const issues = p.catalogs.flatMap(c=>c.report.issues)
  const skips = p.catalogs.flatMap(c=>c.report.skips)
  assert.equal(p.partial,skips.length>0)
  assert.equal(p.summary.skipCount,skips.length)
  assert.equal(p.summary.catalogCount,p.catalogs.length)
  for (const [tag,counts] of [[null,p.summary.statuses],...Object.entries(p.summary.byLocale)]) {
    const rows = issues.filter(i=>!tag || tag===i.locale)
    for (const key of ['introduced','existing','resolved','retired','current'])
      assert.equal(counts[key],rows.filter(i=>i.status===key).length)
    const errors = rows.filter(i=>i.severity==='error').map(i=>i.status)
    assert.equal(counts.blockingErrors,errors.filter(s=>['introduced','current'].includes(s)).length)
    assert.equal(counts.currentErrors,errors.filter(s=>['introduced','existing','current'].includes(s)).length)
  }
  assert.equal(p.summary.blockingErrors,p.summary.statuses.blockingErrors)
  assert.equal(p.summary.currentErrors,p.summary.statuses.currentErrors)
  assert.equal(+!!p.summary.blockingErrors,code)
  return {p,raw:r.stdout}
}
function catalog(value, id='a', source='%lld') {
  const unit = value=>({stringUnit:{state:'translated',value}})
  // Unique unchanged lines give Git stable, unambiguous rename candidates.
  const padding = Object.fromEntries(Array.from({length:24},(_,i)=>[id.repeat(50)+i,{shouldTranslate:false}]))
  return JSON.stringify({sourceLanguage:'en',version:'1.1',strings:{...padding,
    k:{localizations:{en:unit(source),fr:unit(value)}}}},null,2)
}
function put(name,body) {
  const file=join(repo,name)
  mkdirSync(dirname(file),{recursive:true})
  writeFileSync(file,body)
}
const commit = msg=>{git('add','-A');git('commit','-qm',msg);return git('rev-parse','HEAD')}
const move = (from,to)=>renameSync(join(repo,from),join(repo,to))
const staged = ['diff','--staged']
const bad = catalog('%@')
const good = catalog('%lld')
const file = 'main.xcstrings'
const weird = '子目录/多 语 [x] & $! % ' + (process.platform==='win32'?'#':"'\t\n:") + '.xcstrings'
function state() {
  return [git('show-ref'),git('symbolic-ref','HEAD'),readFileSync(join(repo,'.git/index')),
    ...readdirSync(repo,{recursive:true,withFileTypes:true})
      .filter(e=>e.isFile() && !join(e.parentPath,e.name).startsWith(join(repo,'.git')))
      .map(e=>[e.name,readFileSync(join(e.parentPath,e.name))])]
}
try {
  mkdirSync(repo)
  git('init','-q','-b','main')
  git('config','user.name','Delta Test')
  git('config','user.email','delta@example.invalid')
  git('config','core.autocrlf','false')
  put(file,bad)
  git('add','.')
  const first = run(staged,1).p // G17
  assert.equal(first.base,'EMPTY')
  assert.equal(first.head,'INDEX')
  assert.equal(first.summary.statuses.introduced,1)
  put(file,good)
  for (const [name,value] of Object.entries({existing:'%@',fixed:'%@',deleted:'%@',rename:'%@',edited:'%lld',out:'%@'}))
    put(name+'.xcstrings',catalog(value,name))
  put('in.txt',catalog('%@','in'))
  const base = commit('base')
  const diff = ['diff','--base',base]
  assert.deepEqual(run(diff).p.catalogs,[]) // G01
  rmSync(join(repo,'deleted.xcstrings'))
  git('add','.')
  const retired=run(staged).p
  assert.equal(retired.summary.statuses.retired,1)
  assert.equal(retired.summary.blockingErrors,0)
  put('deleted.xcstrings',catalog('%@','deleted'))
  git('add','.')
  put('existing.xcstrings',catalog('old %@','existing'))
  git('add','.')
  assert.equal(run(staged).p.summary.statuses.existing,1) // G03
  put(file,bad)
  git('add','.')
  put(file,good)
  const snapshot=state()
  assert.equal(run(staged,1).p.summary.statuses.introduced,1) // G11
  assert.deepEqual(run(diff).p.catalogs,[])
  assert.deepEqual(state(),snapshot) // G22
  put(file,bad)
  put('copy.xcstrings',good)
  put('fixed.xcstrings',catalog('%lld','fixed'))
  rmSync(join(repo,'deleted.xcstrings'))
  move('rename.xcstrings','moved.xcstrings')
  move('edited.xcstrings','new.xcstrings')
  put('new.xcstrings',catalog('%@','edited'))
  move('in.txt','in.xcstrings')
  move('out.xcstrings','out.txt')
  put(weird,catalog('%@','weird'))
  put('clean.xcstrings',catalog('%lld','clean'))
  put('partial.xcstrings',catalog('%#@files@','partial'))
  const head = commit('changes')
  const {p,raw} = run(diff,1)
  assert.equal(p.head,head)
  assert.equal(p.base,base)
  assert.ok(p.partial)
  const items = Object.fromEntries(p.catalogs.map(c=>[c.headPath || c.basePath,c]))
  for (const [name,change,status] of [
    [file,'modified','introduced'],['existing.xcstrings','modified','existing'], // G02,03
    ['copy.xcstrings','copied'],['fixed.xcstrings','modified','resolved'],['clean.xcstrings','added'], // G04,05
    [weird,'added','introduced'],['deleted.xcstrings','deleted','retired'], // G06,07,13
    ['moved.xcstrings','renamed','existing'],['new.xcstrings','renamed','introduced'], // G08,09
    ['in.xcstrings','added','introduced'],['out.txt','deleted','retired'] // G23
  ]) {
    const c=items[name]
    assert.equal(c.change,change,name)
    assert.deepEqual(c.report.issues.map(i=>i.status),status?[status]:[],name)
    if (status==='retired') assert.equal(c.report.issues[0].reason,'catalog removed')
  }
  assert.equal(items['in.xcstrings'].basePath,'in.txt')
  assert.equal(items['out.txt'].basePath,'out.xcstrings')
  assert.equal(items['moved.xcstrings'].basePath,'rename.xcstrings')
  assert.equal(items['new.xcstrings'].basePath,'edited.xcstrings')
  assert.equal(p.summary.blockingErrors,4) // G10
  assert.equal(raw,run(diff,1).raw) // G21,25
  assert.equal(raw,run(diff,1,join(repo,'子目录')).raw)
  assert.equal(raw,run([...diff,'--repo',repo],1,dir).raw) // G24
  assert.match(run(['diff','--base','invalid;x'],2),/ref/) // G14
  assert.match(run(diff,2,dir),/repository/) // G15
  const noGit = {...env}
  for (const k in noGit) if (k.toUpperCase()==='PATH') delete noGit[k]
  noGit.PATH=dir
  assert.match(run(diff,2,repo,noGit),/Git unavailable/) // G19
  for (const args of [['diff','a','b','--base','main'],[...staged,'--head','main'],
    [...staged,'--merge-base'],[...staged,'--base','main'],['diff','--head','main'],
    ['check','--repo',repo,file],['check','--project','.',file],[...diff,'--base','HEAD'],
    ['diff','--base','--help'],['diff','--project','.'],['diff','--merge-base']]) run(args,2) // G26
  put('broken.xcstrings','{}')
  git('add','.')
  assert.match(run(staged,2),/broken.*version/) // G16
  rmSync(join(repo,'broken.xcstrings'))
  git('add','-A')
  put('untracked.xcstrings',Buffer.from([255]))
  assert.match(run(['check','--project','.'],2),/untracked.*UTF-8/)
  assert.deepEqual(run(staged).p.catalogs,[])
  rmSync(join(repo,'untracked.xcstrings'))
  const project = ['check','--project','.', '--locale','de','--locale','fr']
  put('.git/ignored.xcstrings','{}')
  symlinkSync(repo,join(repo,'loop'),process.platform==='win32'?'junction':'dir')
  if (process.platform!=='win32') symlinkSync(file,join(repo,'link.xcstrings'))
  const full=run(project,1).p // G20
  assert.deepEqual(full.locales,['de','fr'])
  assert.ok(full.catalogs.some(c=>c.headPath===weird))
  assert.equal(full.catalogs.length,git('ls-files').split('\n').filter(n=>n.includes('.xcstrings')).length)
  rmSync(join(repo,'loop'))
  if (process.platform!=='win32') rmSync(join(repo,'link.xcstrings'))
  const link = git('hash-object','-w',file)
  git('update-index','--add','--cacheinfo','120000,'+link+',link.xcstrings')
  assert.match(run(staged,2),/file type/)
  git('update-index','--force-remove','link.xcstrings')
  git('update-index','--add','--cacheinfo','160000,'+base+',module.xcstrings')
  assert.match(run(staged,2),/file type/)
  git('update-index','--force-remove','module.xcstrings')
  // Same identity, three independent transitions in real blobs.
  for (const [name,value] of [['price','%.2f'],['history','%@'],['repair','%@']])
    put(name+'.xcstrings',catalog(value,name,'%.2f'))
  const prices = commit('precision baseline')
  for (const [name,value] of [['price','%@'],['history','still %@'],['repair','%.3f']])
    put(name+'.xcstrings',catalog(value,name,'%.2f'))
  commit('precision changes')
  const joint=run(['diff','--base',prices],1).p
  assert.equal(joint.partial,false)
  assert.equal(joint.summary.blockingErrors,1)
  assert.deepEqual(joint.catalogs.map(c=>[c.headPath,c.report.issues.map(i=>[i.status,i.rule,i.argIndex])]),[
    ['history.xcstrings',[['existing','argument_type',1]]],
    ['price.xcstrings',[['introduced','argument_type',1]]],
    ['repair.xcstrings',[['resolved','argument_type',1]]]
  ])
  const text = spawnSync(process.execPath,[cli,'diff','--base',prices,'--locale','fr'],{cwd:repo,env,encoding:'utf8'})
  assert.equal(text.status,1)
  assert.match(text.stdout,/git-diff.*blocking=1/)
  assert.match(text.stdout,/price\.xcstrings/)
  assert.equal(text.stderr,'')
  calls++
  git('switch','-qc','other',base)
  put(file,catalog('branch %lld'))
  const other=commit('diverge')
  const branches=['diff','--base',head,'--head',other]
  assert.equal(run(branches,1).p.base,head)
  const common=run([...branches,'--merge-base']).p
  assert.equal(common.base,base) // G12
  assert.equal(common.catalogs.length,1)
  const conflict=spawnSync('git',['merge','main'],{cwd:repo,env})
  assert.equal(conflict.status,1)
  assert.ok(git('ls-files','-u').includes(file))
  assert.match(run(staged,2),/Unmerged/) // G18
  console.log('PASS G01–G26, symlink, gitlink and Parser V2 ('+calls+' CLI runs)')
} finally {
  rmSync(dir,{recursive:true,force:true,maxRetries:3})
}
