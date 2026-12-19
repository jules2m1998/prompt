const {test}=require('node:test'),assert=require('node:assert/strict')
const fs=require('node:fs'),v=require('node:vm').createContext({})
for(const f of ['notes','recherche'])require('node:vm').runInContext(fs.readFileSync('prototype/'+f+'.js','utf8'),v)
const notes=v.parseNotes(fs.readFileSync('entretien.prompter.md','utf8')).entries
const index=v.indexQuestions(notes)
const corpus=[
 ['Pouvez-vous vous présenter ?','Que faites-vous dans la vie ?','Présentez-vous en quelques mots.','Parlez-moi de vous.','Quel est votre métier ?','Qui êtes-vous ?','Quel est votre parcours professionnel ?','Décrivez votre profil.','Depuis combien de temps êtes-vous développeur ?','Pouvez-vous résumer votre expérience professionnelle ?'],
 ['De quel projet êtes-vous le plus fier ?','Parlez-moi de l’application que vous avez refaite.','Quelle réalisation vous rend le plus fier ?','Décrivez la refonte de votre application.','Quel est votre plus bel accomplissement ?','Qu’avez-vous modernisé dans l’appli ?','Racontez-moi un projet marquant.','Quel projet vous a donné le plus de fierté ?','Quel projet vous a le plus marqué ?','Parlez-moi de votre plus grande réussite.'],
 ['Comment avez-vous géré un imprévu ?','Et quand le fournisseur a pris du retard ?','Comment avez-vous surmonté cet obstacle ?','Racontez-moi un contretemps.','Comment avez-vous réagi face à une difficulté ?','Avez-vous rencontré des problèmes ?','Comment avez-vous géré le retard du prestataire ?','Parlez-moi d’un événement inattendu.','Comment avez-vous fait face à une complication ?','Quel a été votre plus gros défi ?'],
 ['Pourquoi nous rejoindre ?','Pourquoi voulez-vous travailler avec nous ?','Pourquoi avez-vous postulé ?','Qu’est-ce qui vous attire chez nous ?','Quelle est votre motivation ?','Pourquoi notre entreprise ?','Pourquoi avez-vous choisi notre équipe ?','Qu’est-ce qui vous donne envie de venir ici ?','Pourquoi souhaitez-vous intégrer notre équipe ?','En quoi ce poste vous intéresse-t-il ?'],
 ['Quel salaire souhaitez-vous ?','Avez-vous finalement livré dans les temps ?','Avez-vous respecté la date malgré ce retard ?','Quel était le budget de la refonte ?','Quel est le coût de cette application ?','Combien de jours de retard ?','Où habitez-vous ?','Quand êtes-vous disponible ?','Quel âge avez-vous ?','Quelles langues parlez-vous ?','Quel est le nom du fournisseur ?','Avez-vous un diplôme ?','Quel logiciel de comptabilité utilisez-vous ?','Quelles sont vos prétentions salariales ?','Quel a été le résultat de ce projet ?','Comment gérez-vous les salaires ?','Quel framework utilisez-vous ?','Le retard du prestataire a-t-il été rattrapé ?','Merci pour ces précisions sur la refonte.','Je comprends, ce retard a dû être difficile.'],
 ['Et ce projet ?','Vous pouvez préciser ?','Que s’est-il passé ?','Et ensuite ?','Parlez-moi de ça.','Votre motivation et votre plus grande fierté ?','Quel est votre métier et pourquoi nous rejoindre ?','Pouvez-vous en dire davantage ?','De quel projet êtes-vous fier et comment avez-vous géré un imprévu ?','Quel projet marquant et quelles difficultés ?']
]
for(const [i,items] of corpus.entries())for(const q of items)test(q,()=>{
 assert.equal(v.searchNotes(index,q).id,i<4?i:-1)
})
test('Une phrase provisoire ou issue du lecteur ne déclenche rien',()=>{
 for(const args of [['reader',true],['remote',false]])assert.equal(v.searchNotes(index,notes[2].q,...args).id,-1)
})
test('Le résultat dépend du contenu et de l’ordre du document',()=>{
 const custom=v.parseNotes('# Atelier\n## Lieu\n? Où se déroule la formation ?\nÀ Lyon.\n## Dates\n? Quand commence la formation ?\nEn mars.')
 assert.equal(v.searchNotes(v.indexQuestions(custom.entries),'Quand commence la formation ?').id,1)
 assert.equal(v.searchNotes(v.indexQuestions([...notes].reverse()),'Comment avez-vous surmonté cet obstacle ?').id,1)
 assert.equal(v.searchNotes(v.indexQuestions([notes[2],notes[2]]),notes[2].q).id,-1)
})
