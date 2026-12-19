const {test}=require('node:test')
const assert=require('node:assert/strict')
const fs=require('node:fs')
const v=require('node:vm').createContext({})
for(const file of ['notes','suivi'])require('node:vm').runInContext(fs.readFileSync('prototype/'+file+'.js','utf8'),v)
const words=v.parseNotes(fs.readFileSync('entretien.prompter.md','utf8')).entries[0].words
const cases=[
 ['lecture',0,'Je suis développeur full stack depuis 5 ans',7],
 ['omissions',0,'Je suis développeur depuis 5 ans et je travaille sur des applications web et mobiles.',18],
 ['hésitation',0,'Je suis… euh, je suis développeur full stack depuis cinq ans.',7],
 ['répétition',7,'Je suis développeur full stack depuis cinq ans.',7],
 ['pause',7,'',7],
 ['mots courants',7,'et je suis dans la',7],
 ['reprise',18,'J’aime travailler avec les équipes produit.',24],
 ['sans mots communs',7,'Mon métier consiste à créer des logiciels pour les téléphones.',7],
 ['interruption',7,words.slice(7).join(' '),7,{source:'remote'}],
 ['provisoire',0,words.join(' '),0,{stable:false}],
 ['avant correction',7,words.slice(7).join(' '),7,{revision:5}],
 ['fin',32,words.join(' '),32]
]
for(const [name,start,text,end,other] of cases)test(name,()=>{
 assert.equal(v.follow(words,start,{text,...other}).position,end)
})
