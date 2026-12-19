const again='Et concrètement, qu’avez-vous fait ?'
const talkSteps=[
 'Comment avez-vous géré le retard du fournisseur ?',
 again,
 'Et comment votre équipe a-t-elle réagi à ça ?',
 'Parlez-moi de la refonte de votre application mobile.',
 again,
 'Passons à autre chose. Pourquoi voulez-vous travailler avec nous ?',
 'Quelles sont vos prétentions salariales ?',
 'Revenons au retard du fournisseur. Quelle a été votre réaction ?'
]
let turn=0,thread=newThread(),lastPhrase=''
function clearTalk(){
 thread=newThread();lastPhrase=''
 $('followup').value=''
 $('lastTurn').replaceChildren()
 $('thisTurn').replaceChildren()
 $('threadResult').replaceChildren()
}
function startTalk(){
 document.body.classList.add('testing','asking')
 $('dialogue').hidden=false
 $('steps').replaceChildren(...talkSteps.map((text,i)=>{
  const b=node('button','',String(i+1))
  b.title=text;b.setAttribute('aria-label','Étape '+(i+1)+' · '+text)
  b.onclick=()=>jumpTo(i)
  return b
 }))
 jumpTo(1)
}
function jumpTo(i){
 const continuation=i===turn+1&&lastPhrase===talkSteps[turn]
 clearTalk()
 if(!continuation)present(null)
 turn=i
 for(const [j,b] of [...$('steps').children].entries())b.setAttribute('aria-pressed',String(j===turn))
 $('turnBack').disabled=i===0
 $('turnNext').textContent=i===talkSteps.length-1?'Rejouer ↻':'Suivant →'
 for(const text of talkSteps.slice(0,i)){
  thread=nextTurn(questionIndexCache,thread,text).next
  lastPhrase=text
 }
 submitTurn(talkSteps[i])
}
function submitTurn(text){
 const result=nextTurn(questionIndexCache,thread,text)
 const subject=id=>sections[id]?.name||'Aucun sujet'
 const old=subject(result.before)
 const current=subject(result.next.topic)
 const previous=$('lastTurn')
 previous.replaceChildren()
 if(lastPhrase)previous.append(node('span','muted','Avant · '+lastPhrase))
 $('thisTurn').textContent='« '+text+' »'
 lastPhrase=text
 thread=result.next
 if(!result.ignore)receive(result.id,text,result.excerpt)
 const out=$('threadResult')
 const row=node('div','topicLine')
 row.append(node('strong','',result.label),node('i'))
 if(old!==current)row.append(node('span','former',old),node('span','former','→'))
 row.append(node('span','currentTopic',current))
 out.replaceChildren(row,node('p','muted',result.why))
 if(result.id>=0){
  const quote=result.excerpt||sections[result.id].body
  out.append(node('div','quote',quote))
 }else out.append(node('div','noAnswer','Aucune nouvelle suggestion.'))
}
$('turnBack').onclick=()=>jumpTo(turn-1)
$('turnNext').onclick=()=>jumpTo((turn+1)%talkSteps.length)
$('restartTalk').onclick=()=>jumpTo(0)
$('continueTalk').onsubmit=e=>{
 e.preventDefault()
 const text=$('followup').value.trim()
 if(!text)return
 submitTurn(text)
 $('followup').value=''
 $('turnNext').textContent='Suite du scénario →'
}
$('forget').onclick=()=>{
 clearTalk();present(null)
 $('thisTurn').textContent='Sujet oublié'
 $('threadResult').textContent='Essaie une relance sans contexte ou nomme un sujet.'
}
$('expire').onclick=()=>{
 thread.until=Date.now()-120000
 present(null)
 $('threadResult').textContent='Deux minutes se sont écoulées. Essaie « Et concrètement ? » ou nomme un sujet.'
}
