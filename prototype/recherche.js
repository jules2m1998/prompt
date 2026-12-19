// Recherche déterministe en français pour la maquette. Aucun appel distant.
function plainQuestion(s){
 return s.toLowerCase().normalize('NFD').replace(/\p{M}/gu,'').replace(/œ/g,'oe').replace(/[^a-z0-9]+/g,' ').trim()
}
const families=[
 ['Parcours',/\b(present(?:ation|er|ez)|parcours professionnel|parcours de carriere|qui etes|faites vous dans la vie|votre metier|profil|experience professionnelle|biographie|parlez moi de vous|depuis combien de temps)\b/],
 ['Projet marquant',/\b(projet marquant|fier|fiere|fierte|realisation|accomplissement|reussite|succes|projet (?:memorable|significatif|important|prefere)|projet (?:qui )?vous a (?:le plus )?marque)\b/],
 ['Refonte',/\b(refonte|refait\w*|revu\w*|repenser|repense\w*|modernis\w*|remani\w*|redesign\w*|refaire|renov\w*)\b/],
 ['Imprévu',/\b(imprevu\w*|incident\w*|difficulte\w*|obstacle\w*|aleas?|contretemps|pepins?|problemes?|inattendu\w*|embuches?|complication\w*|defis?|crises?|galere\w*|mal passe|ne s est pas passe comme prevu)\b/],
 ['Retard',/\b(retard\w*|decalage\w*|derap\w*|glissement|decale\w*|prend du temps|perdu du temps|hors delai\w*)\b/],
 ['Réaction',/\b(gerer|gere\w*|reacti\w*|reagi\w*|reagir|fait face|faire face|surmont\w*|resolu\w*|solution\w*|mesures?|debrouill\w*|affront\w*|pris les choses en main)\b/],
 ['Motivation',/\b(motivation\w*|motiv\w*|rejoind\w*|postul\w*|candidature|attir\w*|interess\w*|envie de (?:venir|travailler|integrer)|travailler (?:avec nous|chez|ici)|pourquoi (?:nous|notre entreprise|cette entreprise|ce poste)|choisi notre|vous pousse|integrer (?:notre|l equipe))\b/],
 ['Prestataire',/\b(fournisseurs?|prestataires?|sous traitants?|partenaires?)\b/],
 ['Application',/\b(applis?|applications?|logiciels?)\b/],
 ['Rémunération',/\b(remuner\w*|salair\w*|pretentions|salarial\w*|paie|paye\w*)\b/],
 ['Budget',/\b(budgets?|cout\w*|depens\w*|euros?)\b/],
 ['Résultat',/\b(resultats?|rattrap\w*|resorb\w*|recupere\w*|finalement|dans les temps|a temps|a la date|tenu (?:les|le)|respect\w* (?:les|le|la)|livr(?:e|es|ee|ees)|reussi a|abouti|impact|chiffre\w*|combien de jours|combien de semaines|issue)\b/]
]
const stopQuery=new Set('a ai au aux avez avoir avons cela ce ces cette chez comment dans de des du elle en est et ete fait faites il ils je la le les leur lui ma me mes moi mon ne nos notre nous on ou par parle parler parlez pas peu peux plus pour pouvez pourquoi pourriez que quel quelle quelles quels qui quoi sa se ses son sur suis tel tu un une vos votre vous'.split(' '))
function signals(text){
 const plain=plainQuestion(text)
 return {plain,concepts:families.filter(([,re])=>re.test(plain)).map(([label])=>label),
  terms:[...new Set(plain.split(' ').filter(t=>t.length>=4&&!stopQuery.has(t)).map(t=>t.replace(/s$/,'')))]}
}
function indexQuestions(entries){
 return entries.map((entry,id)=>({id,entry,body:signals(entry.body),heading:signals(entry.name),questions:entry.questions.map(signals)}))
}
function searchNotes(index,transcript,origin='remote',stable=true){
 const reject=(reason,ranked=[])=>({id:-1,reason,ranked})
 if(origin!=='remote')return reject('Ta voix est réservée au suivi de lecture.')
 if(!stable)return reject('La question est encore en cours.')
 const text=transcript.trim()
 const q=signals(text)
 if(!q.plain)return reject('Aucune parole à traiter.')
 if(!/[?？]/.test(text)&&!(/^(?:alors |et |donc |maintenant )?(?:aimerais|je voudrais|j aimerais|dites|decrivez|expliquez|presentez|parle|raconte|donnez|pourriez|peux|pouvez|comment|pourquoi|quand|quel|que |qui |combien|est ce|qu est ce|avez vous|etes vous)/.test(q.plain)))return reject('Aucune question ou demande claire détectée.')
 const overlap=(a,b)=>a.filter(v=>b.includes(v))
 const ranked=index.filter(s=>s.questions.length).map(s=>{
  function compare(ref){
   const tags=overlap(q.concepts,ref.concepts),terms=overlap(q.terms,ref.terms)
   const exact=ref.plain===q.plain
   return {exact,tags,terms,weight:tags.length*3+terms.length*2+(exact?12:0)}
  }
  const best=s.questions.map((ref,i)=>({...compare(ref),i})).sort((a,b)=>b.weight-a.weight)[0]
  const body=compare(s.body),heading=compare(s.heading)
  const tags=[...new Set([...best.tags,...heading.tags,...body.tags])]
  const terms=[...new Set([...best.terms,...heading.terms,...body.terms])]
  let score=best.weight+heading.weight/2+body.weight/2
  if(!best.weight&&!heading.weight&&body.tags.some(t=>['Refonte','Retard'].includes(t)))score+=2
  const required=q.concepts.filter(t=>['Résultat','Rémunération','Budget'].includes(t))
  const missing=required.find(t=>!s.body.concepts.includes(t))
  return {id:s.id,score,terms,tags,missing,exact:best.exact,question:s.entry.questions[best.i]}
 }).sort((a,b)=>b.score-a.score)
 const [best,second]=ranked
 if(!best)return reject('Ce document ne contient aucune question préparée.')
 if(best.missing)return reject(best.missing==='Résultat'?'Les notes ne confirment pas le résultat demandé. Une proposition ne suffit pas.':'Les notes ne précisent pas cette information.',ranked)
 if(best.score<3||(!best.tags.length&&best.terms.length<2&&!best.exact))return reject('Pas assez d’indices pour choisir un passage de tes notes.',ranked)
 if(second&&(second.tags.length||second.terms.length>=2||second.exact)&&second.score>=3&&(best.score-second.score<2||(!best.exact&&second.tags.some(t=>!best.tags.includes(t)))))return reject('Plusieurs passages sont plausibles. La question demande une précision.',ranked)
 return {id:best.id,reason:best.exact?'Question déjà préparée.':'Formulation rapprochée des notes.',ranked}
}
