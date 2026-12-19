const {test}=require('node:test')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const vm=require('node:vm')
const api=vm.createContext({})
vm.runInContext(fs.readFileSync('prototype/notes.js','utf8'),api)
const {parseNotes,formatNotes}=api
const sample=fs.readFileSync('entretien.prompter.md','utf8')
test('Le fichier exemple et la copie intégrée restent identiques',()=>{
 const html=fs.readFileSync('prototype/index.html','utf8')
 assert.equal(html.split('const source=`')[1].split('`')[0].trim(),sample.trim())
 assert.equal(formatNotes(parseNotes(sample)),sample)
})
test('UTF-8, marque initiale et retours Windows',()=>{
 assert.equal(formatNotes(parseNotes('\uFEFF'+sample.replaceAll('\n','\r\n'))),sample)
})
test('Le corps seul détermine les mots à lire',()=>{
 const [item]=parseNotes('# T\n## Test\n? Essai ?\n? Encore ?\n= Aperçu\n\nMon texte.\n\nMa suite.').entries
 assert.equal(item.questions.length,2)
 assert.equal(item.preview,'Aperçu')
 assert.equal(item.words.join(' '),'Mon texte. Ma suite.')
 assert.equal(item.body,'Mon texte.\n\nMa suite.')
})
test('Un identifiant généré ne remplace pas un identifiant existant',()=>{
 const doc=parseNotes('# T\n## A\nx\n## B {#section-1}\ny')
 assert.notEqual(doc.entries[0].id,doc.entries[1].id)
 assert.equal(doc.entries[1].id,'section-1')
 assert.equal(formatNotes(parseNotes(formatNotes(doc))),formatNotes(doc))
})
for(const [name,text] of [
 ['sans titre','## Une section\ntexte'],
 ['sans section','# Mon texte'],
 ['sans réponse','# T\n## A\n? Question ?'],
 ['titre répété','# T\n# B\n## A\ntexte'],
 ['aperçu en double','# T\n## A\n= X\n= Y\ntexte'],
 ['question après le corps','# T\n## A\ntexte\n? X'],
 ['question vide','# T\n## A\n? \ntexte'],
 ['identifiant dupliqué','# T\n## A {#id}\nx\n## B {#id}\ny'],
 ['identifiant invalide','# T\n## A {#0}\nx']
])test('Rejet du document '+name,()=>assert.throws(()=>parseNotes(text)))
test('Les styles ne modifient pas les mots à lire',()=>{
 const doc=parseNotes('# T\n## Début\n**En _deux_ mots**, <u>merci</u>.')
 const item=doc.entries[0]
 assert.equal(item.body,'En deux mots, merci.')
 assert.equal(item.styles[3],3)
 assert.equal(item.styles[14],4)
 assert.deepEqual(parseNotes(formatNotes(doc)).entries[0].styles,item.styles)
})
test('Les caractères réservés saisis comme texte restent littéraux',()=>{
 const doc=parseNotes('# T\n## Début\nBonjour')
 const body='? Question\n= résultat\n# Titre\n## note\n**texte** _mot_ <u> \\'
 Object.assign(doc.entries[0],{body,styles:[]})
 assert.equal(parseNotes(formatNotes(doc)).entries[0].body,body)
})
test('Combinaisons de styles sur des caractères contigus',()=>{
 const doc=parseNotes('# T\n## Début\nabcdefgh')
 const styles=[0,1,2,3,4,5,6,7]
 doc.entries[0].styles=styles
 assert.deepEqual([...parseNotes(formatNotes(doc)).entries[0].styles],styles)
})
test('Repères hors du texte prononcé, durée et accentuation conservées',()=>{
 const raw=fs.readFileSync('repetition.prompter.md','utf8')
 const doc=parseNotes(raw)
 const entry=doc.entries[0]
 assert.equal(entry.words.length,21)
 assert.equal(entry.cues[0].note,'Regarde la caméra')
 assert.equal(entry.cues[1].pause,1)
 assert.equal(entry.styles[entry.body.indexOf('cinq')],8)
 assert.equal(formatNotes(doc),raw)
 assert.throws(()=>parseNotes('# T\n## Début\n[[jeu:Souris]]'))
})
