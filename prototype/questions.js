// Les exemples passent par la même recherche que la saisie libre.
const interviewCases=[
 ['Retard','Comment avez-vous réagi quand votre prestataire a pris du retard ?'],
 ['Parcours','Que faites-vous dans la vie ?'],
 ['Projet','Parlez-moi de l’application que vous avez refaite.'],
 ['Motivation','Qu’est-ce qui vous donne envie de travailler avec nous ?'],
 ['Deux sujets','De quel projet êtes-vous fier et comment avez-vous géré un imprévu ?'],
 ['Résultat','Malgré le retard du fournisseur, avez-vous finalement livré dans les temps ?'],
 ['Salaire','Quelles sont vos prétentions salariales ?'],
 ['Simple remarque','Je comprends, ce retard a dû être difficile.']
]
function startQuestions(){
 document.body.classList.add('testing','asking')
 $('inquiry').hidden=false
 $('queries').replaceChildren(...interviewCases.map(([label,text])=>{
  const b=node('button','',label)
  b.onclick=()=>{
   $('utterance').value=text
   $('origin').value='remote'
   $('partial').checked=false
   askNotes()
  }
  return b
 }))
 $('queries').firstChild.click()
}
function expressionFor(text,tag){
 const pattern=families.find(([label])=>label===tag)[1]
 const normalized=plainQuestion(text)
 const match=normalized.match(pattern)
 if(!match)return ''
 const from=normalized.slice(0,match.index).split(' ').filter(Boolean).length
 const parts=text.match(/[\p{L}\p{N}]+/gu)||[]
 return parts.slice(from,from+match[0].split(' ').length).join(' ')
}
function askNotes(){
 const text=$('utterance').value.trim()
 const result=searchNotes(questionIndexCache,text,$('origin').value,!$('partial').checked)
 const found=result.id>=0
 const item=sections[result.id]
 for(const [i,b] of [...$('queries').children].entries())
  b.setAttribute('aria-pressed',String(interviewCases[i][1]===text))
 const out=$('verdict')
 out.replaceChildren()
 if($('origin').value==='remote'&&!$('partial').checked)receive(result.id,text)
 const best=result.ranked[0]
 out.append(node('strong','',found?'Passage retrouvé · '+item.name:'Aucune nouvelle suggestion'))
 if(found){
  out.append(node('p','muted','Question préparée dans tes notes'))
  out.append(node('div','questionPair','« '+best.question+' »'))
  const tags=node('div','reasons')
  const pairs=new Set()
  for(const tag of best.tags){
   const phrase=expressionFor(text,tag)
   const ref=expressionFor(best.question,tag)||expressionFor(item.body,tag)||expressionFor(item.name,tag)
   pairs.add(plainQuestion(phrase)===plainQuestion(ref)?phrase:phrase+' ↔ '+ref)
  }
  for(const pair of (pairs.size?[...pairs]:best.terms).slice(0,5))tags.append(node('span','',pair))
  if(tags.children.length)out.append(tags)
  out.append(node('p','muted',queued!==null?'La nouvelle suggestion attend sous la réponse ouverte.':'Survole la capsule sous le prompteur pour lire la réponse préparée.'))
 }else out.append(node('p','muted',result.reason))
 $('compareNotes').hidden=!result.ranked.length
 $('rankings').replaceChildren(...result.ranked.map(row=>{
  const box=node('div','candidate')
  const section=sections[row.id]
  const name=node('strong','',section.name)
  box.append(name,node('small','muted',row.id===result.id?'Retenu':row.missing?'Information absente':row.score?'Indices partiels':'Aucun indice'))
  box.append(node('div','',section.body))
  if(row.id===result.id)box.classList.add('picked')
  return box
 }))
}
$('askForm').onsubmit=e=>{e.preventDefault();askNotes()}
$('utterance').onkeydown=e=>{if(e.key==='Enter'&&!e.shiftKey){e.preventDefault();askNotes()}}
$('origin').onchange=$('partial').onchange=askNotes
$('utterance').oninput=()=>{
 for(const b of $('queries').children)b.setAttribute('aria-pressed','false')
 $('verdict').textContent='Appuie sur Entrée pour tester cette formulation.'
 $('compareNotes').hidden=true
}
$('heardQuestion').onkeydown=e=>{if(e.key==='Enter')$('go').click()}
new ResizeObserver(([entry])=>{
 if(document.body.classList.contains('asking'))document.querySelector('main').style.setProperty('--replyHeight',entry.contentRect.height+'px')
}).observe($('suggestion'))
