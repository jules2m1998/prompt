// Contrôle des données fictives. Ce test ne mesure aucun modèle.
const {test}=require('node:test')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const cases=require('./conversation-v1.json')
const doc=fs.readFileSync('entretien.prompt.md','utf8')
const ids=new Set()
for(const part of doc.split(/^## /m).slice(1)){
 const [heading,...lines]=part.split('\n')
 const section=heading.match(/\{#([^}]+)\}/)[1]
 lines.filter(s=>s.trim()&&!/^[?=] /.test(s)).forEach((_,i)=>ids.add(section+'/'+(i+1)))
}
test('Identifiants indépendants et notes de référence',()=>{
 assert.equal(new Set(cases.map(c=>c.id)).size,cases.length)
 assert.equal(doc,fs.readFileSync('entretien.prompter.md','utf8'))
})
for(const c of cases)test('Corpus V1 · '+c.id,()=>{
 assert.ok(c.expected===null||ids.has(c.expected))
 assert.ok(c.turns.length)
 let at=-1
 for(const turn of c.turns){
  assert.ok(['reader','remote'].includes(turn.source))
  assert.ok(Number.isFinite(turn.at)&&turn.at>at&&turn.text.trim())
  at=turn.at
 }
 if(c.turns.at(-1).source==='reader')assert.equal(c.expected,null)
})
test('Même demande à 599 puis 600 secondes du repère',()=>{
 const [c,d]=['C','D'].map(id=>cases.find(x=>x.id===id))
 assert.deepEqual(c.turns[0],d.turns[0])
 assert.equal(c.turns[1].text,d.turns[1].text)
 assert.deepEqual([c,d].map(x=>x.turns[1].at-x.turns[0].at),[599,600])
 assert.ok(c.expected&&d.expected===null)
})
