const {test}=require('node:test'),assert=require('node:assert/strict')
const fs=require('node:fs'),v=require('node:vm').createContext({})
for(const f of ['notes','recherche','contexte'])require('node:vm').runInContext(fs.readFileSync('prototype/'+f+'.js','utf8'),v)
const notes=v.parseNotes(fs.readFileSync('entretien.prompter.md','utf8')).entries
const index=v.indexQuestions(notes)
const ask=(s,text,opts={})=>v.nextTurn(index,s,text,{now:100,...opts})
const first=ask(v.newThread(),'Comment avez-vous géré le retard du fournisseur ?').next
const second=ask(first,'Parlez-moi de la refonte de votre application mobile.').next
const follow='Et concrètement, qu’avez-vous fait ?'
test('La même relance sélectionne deux phrases des notes',()=>{
 for(const [s,key] of [[first,'proposé'],[second,'observer les utilisateurs']]){
  const r=ask(s,follow)
  assert.equal(r.id,s.topic)
  assert.ok(r.excerpt.includes(key)&&notes[r.id].body.includes(r.excerpt))
 }
})
test('Changement implicite et retour au sujet précédent',()=>{
 assert.notEqual(first.topic,second.topic)
 assert.equal(ask(second,'Revenons au sujet précédent.').id,first.topic)
})
test('Une réaction non documentée ne remplace pas le sujet',()=>{
 const r=ask(first,'Et comment votre équipe a-t-elle réagi à ça ?')
 assert.equal(r.id,-1)
 assert.equal(r.next.topic,first.topic)
})
for(const q of ['Et vos loisirs ?','Quel salaire souhaitez-vous ?','Passons à autre chose.','Votre motivation et votre plus grande fierté ?']){
 test('Rupture ou ambiguïté · '+q,()=>{
  const r=ask(first,q)
  assert.equal(r.id,-1)
  assert.equal(ask(r.next,follow).id,-1)
 })
}
test('La validité se termine à 90 secondes ou après trois relances',()=>{
 assert.equal(ask(first,follow,{now:90099}).id,first.topic)
 assert.equal(ask(first,follow,{now:90100}).id,-1)
 let s=first
 for(let i=0;i<3;i++)s=ask(s,follow).next
 assert.equal(ask(s,follow).id,-1)
})
test('Parole du lecteur et transcription provisoire ignorées',()=>{
 for(const opts of [{origin:'reader'},{stable:false}]){
  const r=ask(first,'Pourquoi nous rejoindre ?',opts)
  assert.ok(r.ignore)
  assert.equal(r.next,first)
 }
})
test('Le nombre de développeurs appartient seulement à la refonte',()=>{
 const q='Et combien de développeurs ?'
 assert.equal(ask(first,q).id,-1)
 assert.match(ask(second,q).excerpt,/trois développeurs/)
 assert.equal(ask(v.newThread(),q).id,-1)
})
