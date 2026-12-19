// Simulated remote questions. No microphone, remote audio or model is connected.
const suggestion=$('suggestion')
let suggested=null,queued=null,bookmark=null,pinned=false,enabled=true,leaveTimer
let queuedQuestion='',queuedExcerpt=''
function previewFor({preview,words}){
 if(preview)return preview
 // Keep the original wording when the author hasn't supplied a short version.
 const excerpt=[]
 for(const word of words){
  if(excerpt.length && excerpt.join(' ').length+word.length+1>72)break
  excerpt.push(word)
  if(/[.!?…]$/.test(word))return excerpt.join(' ')
 }
 return excerpt.join(' ')+(excerpt.length<words.length?'…':'')
}
function availableHeight(){
 const space=innerHeight-island.getBoundingClientRect().bottom-18
 suggestion.style.setProperty('--available',Math.max(88,space)+'px')
}
new ResizeObserver(availableHeight).observe(island)
window.addEventListener('resize',availableHeight)

function expand(open){
 clearTimeout(leaveTimer)
 if(open)availableHeight()
 suggestion.classList.toggle('expanded',open)
 $('peek').setAttribute('aria-expanded',String(open))
 $('pinHint').textContent=open?(pinned?'Détacher':'Épingler'):''
 $('peek').title=open?(pinned?'Détacher la réponse':'Épingler la réponse'):'Survoler pour lire, cliquer pour épingler'
 if(!open)suggestion.scrollTop=0
}
function fold(){
 pinned=false
 expand(false)
 if(queued!==null)present(queued,queuedQuestion,queuedExcerpt)
}
function present(id,question,excerpt){
 suggested=id;queued=null
 queuedQuestion='';queuedExcerpt=''
 $('pending').hidden=true
 suggestion.hidden=id===null
 if(id===null){fold();return}
 const item=sections[id]
 $('topic').textContent=excerpt||previewFor(item)
 $('asked').textContent=question||item.q
 $('answer').textContent=item.words.join(' ')
 suggestion.scrollTop=0
 expand(pinned)
}
function receive(id,question,excerpt=''){
 if(!enabled)return
 if(id<0){
  queued=null;$('pending').hidden=true
  if(!suggestion.classList.contains('expanded'))present(null)
  $('status').textContent='Aucun passage trouvé. La lecture continue.'
  return
 }
 question=question||$('question').selectedOptions[0].textContent
 if(suggestion.classList.contains('expanded')){
  queued=id===suggested&&question===$('asked').textContent?null:id;queuedQuestion=question;queuedExcerpt=excerpt
  $('pending').hidden=queued===null
  $('pending').textContent=queued===null?'':'Suggestion suivante · '+(queuedExcerpt||previewFor(sections[queued]))+' →'
  $('status').textContent=queued===null?'Suggestion déjà visible.':'Nouvelle question en attente. Réponse actuelle conservée.'
 }else{
  present(id,question,excerpt)
  $('status').textContent='Suggestion prête sous le prompteur. Survole-la pour la lire.'
 }
}
suggestion.onpointerenter=e=>{if(e.pointerType==='mouse')expand(true)}
suggestion.onpointerleave=()=>{
 if(!pinned&&!suggestion.matches(':focus-visible, :has(:focus-visible)'))leaveTimer=setTimeout(fold,200)
}
suggestion.onfocusin=e=>{if(e.target.matches(':focus-visible'))expand(true)}
suggestion.onfocusout=e=>{
 if(!pinned&&!suggestion.contains(e.relatedTarget)&&!suggestion.matches(':hover'))fold()
}
$('peek').onclick=()=>{
 pinned=!pinned
 if(pinned)expand(true)
 else fold()
}
$('pending').onclick=()=>{pinned=true;present(queued,queuedQuestion,queuedExcerpt)}
$('dismiss').onclick=()=>{pinned=false;present(queued,queuedQuestion,queuedExcerpt)}
function setBookmark(saved){
 bookmark=saved
 $('resume').hidden=!saved
 island.classList.toggle('responding',!!saved)
}
$('promote').onclick=()=>{
 if(!bookmark)setBookmark({section:$('section').selectedIndex,word:pos})
 $('section').selectedIndex=suggested
 load()
 pinned=false;present(queued,queuedQuestion,queuedExcerpt)
 $('panel').hidden=true
 $('resume').focus({preventScroll:true})
}
$('resume').onclick=()=>{
 const saved=bookmark
 setBookmark(null)
 $('section').selectedIndex=saved.section
 load();show(saved.word)
}
$('model').onclick=()=>{
 enabled=!enabled
 $('model').setAttribute('aria-pressed',String(enabled))
 $('model').textContent=enabled?'Suggestions activées':'Suggestions désactivées'
 $('ai').disabled=!enabled
 if(!enabled){
  liveThread=newThread()
  present(null)
  if(mode)$('panel').hidden=true
 }
}
present(2)
