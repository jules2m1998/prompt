// Desktop shell for the design prototype. Keep documents in memory only.
const paths={
 grid:'M3 3h7v7H3zM14 3h7v7h-7zM3 14h7v7H3zM14 14h7v7h-7z',
 list:'M3 5h1m4 0h13M3 12h1m4 0h13M3 19h1m4 0h13',
 folder:'M2 6q0-2 2-2h6l2 3h8q2 0 2 2v9q0 2-2 2H4q-2 0-2-2z',
 notch:'M2 5h5q1 0 1.5 1.5Q9 8 10 8h4q1 0 1.5-1.5Q16 5 17 5h5M5 11h14M5 15h14M5 19h8',
 library:'M3 4h4v16H3zM10 4h4v16h-4zM16 5l3-1 3 15-3 1z',
 star:'M12 2l3.2 6.55 7.2 1.05-5.2 5.05 1.2 7.15-6.4-3.4-6.4 3.4 1.2-7.15L1.6 9.6l7.2-1.05z',
 clock:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M12 6v6l4 2',
 guide:'M21 12a9 9 0 1 1-18 0 9 9 0 1 1 18 0M10 9a2.2 2.2 0 1 1 3.5 1.8Q12 12 12 13.2M12 17v-.4',
 tune:'M3 7h3m5 0h10M3 17h10m5 0h3M11 7a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0M18 17a2.5 2.5 0 1 1-5 0 2.5 2.5 0 1 1 5 0',
 search:'M17 10a7 7 0 1 1-14 0 7 7 0 1 1 14 0M15 15l6 6',
 import:'M12 2v13m-5-5 5 5 5-5M3 15v4q0 2 2 2h14q2 0 2-2v-4',
 plus:'M12 4v16M4 12h16',play:'M6 4Q6 2 8 3L21 11Q22 12 21 13L8 21Q6 22 6 20Z',
 mic:'M9 6a3 3 0 0 1 6 0v6a3 3 0 0 1-6 0zM5 10v2a7 7 0 0 0 14 0v-2M12 19v3',
 board:'M2 4h20M4 4v12h16V4M12 16v4m-4 2 4-2 4 2M8 12l3-3 2 1 3-3',
 talk:'M4 4h16q2 0 2 2v10q0 2-2 2H9l-5 4v-4q-2 0-2-2V6q0-2 2-2M7 9h10M7 13h6',
 file:'M5 3h10l4 4v14H5zM9 11h6m-6 4h6'
}
function node(tag,cls,text){
 const n=document.createElement(tag)
 if(cls)n.className=cls
 if(text!==undefined)n.textContent=text
 return n
}
function icon(key){
 const svg=document.createElementNS('http://www.w3.org/2000/svg','svg')
 svg.setAttribute('viewBox','0 0 24 24')
 svg.setAttribute('class','ico')
 svg.setAttribute('aria-hidden','true')
 const path=document.createElementNS(svg.namespaceURI,'path')
 path.setAttribute('d',paths[key])
 if(key==='play')path.setAttribute('fill','currentColor')
 svg.append(path)
 return svg
}
for(const n of document.querySelectorAll('[data-symbol]')){
 if(!n.title)n.title=n.textContent
 n.prepend(icon(n.dataset.symbol))
}

const defaults={appearance:'auto',font:'system',width:580,speed:140,size:23,rows:4,reduce:false}
let prefs={...defaults}
const scheme=matchMedia('(prefers-color-scheme: dark)')
for(const parent of [document.querySelector('.appearance'),$('themes')]){
 for(const [key,title] of Object.entries({light:'Clair',dark:'Sombre',auto:'Système'})){
  const button=node('button','',title)
  button.dataset.appearance=key
  button.onclick=()=>{prefs.appearance=key;syncLook()}
  parent.append(button)
 }
}
function syncLook(){
 const root=document.documentElement
 root.dataset.look=prefs.appearance==='auto'?(scheme.matches?'dark':'light'):prefs.appearance
 for(const b of document.querySelectorAll('[data-appearance]'))b.setAttribute('aria-pressed',String(b.dataset.appearance===prefs.appearance))
}
scheme.addEventListener('change',syncLook)
for(let i=1;i<=12;i++)$('rowPref').add(new Option(i+(i===1?' ligne':' lignes'),i))
function syncSettings(){
 syncLook()
 $('sizePref').value=prefs.size
 $('speedPref').value=prefs.speed
 $('rowPref').value=prefs.rows
 $('motionPref').checked=prefs.reduce
 $('widthPref').value=prefs.width
 $('fontPref').value=prefs.font
 $('widthValue').textContent=prefs.width+' pt'
 $('read').style.fontFamily=prefs.font==='serif'?'Georgia,serif':''
 $('sizeValue').textContent=prefs.size+' pt'
 $('speedValue').textContent=prefs.speed+' mots/min'
 document.documentElement.classList.toggle('slow',prefs.reduce)
 island.style.setProperty('--typeSize',prefs.size+'px')
 island.style.setProperty('--leading',Math.round(prefs.size*1.4)+'px')
 layout()
 refreshPreview()
}
for(const [id,key] of [['sizePref','size'],['widthPref','width'],['fontPref','font'],['speedPref','speed'],['rowPref','rows'],['motionPref','reduce']]){
 $(id).oninput=e=>{
  prefs[key]=key==='reduce'?e.target.checked:key==='font'?e.target.value:+e.target.value
  if(key==='width')width=prefs.width
  if(key==='speed'){readingSpeed=prefs.speed;refreshTempo()}
  if(key==='rows')rows=prefs.rows
  syncSettings()
 }
}
$('defaults').onclick=()=>{
 prefs={...defaults};readingSpeed=prefs.speed;rows=prefs.rows;width=prefs.width;resetSample();syncSettings()
}
$('doneSettings').onclick=()=>{$('settings').close();render()}
syncSettings()

let activeFilter='all',running=null,editRecord=null,sessionRecord=null,stamp=0,conversation=false,voiceMode=false
const examples=[
 currentNotes,
 parseNotes(`# Présentation du produit
## Le besoin
? Pourquoi avoir créé cet outil ?
= Garder le regard près de la caméra
Pendant une présentation vidéo, je passais mon temps à chercher la prochaine ligne de mes notes. J’ai voulu rapprocher mes repères de la caméra.
## La démonstration
? Comment fonctionne la lecture ?
Je commence par préparer mon texte. Je règle la largeur de lecture puis je place mes notes au-dessus de la présentation.
## La suite
? Quelle est la prochaine étape ?
Nous allons observer dix personnes préparer et présenter un sujet de leur choix. Nous mesurerons à quels moments elles perdent le fil.`),
 parseNotes(`# Podcast · Le déclic
## Ouverture
? Quel est le thème de cet épisode ?
= Changer de voie après une première carrière
Aujourd’hui, nous rencontrons des personnes qui ont changé de voie. À quel moment une envie devient-elle un projet ?
## Première question
Notre invitée a quitté son atelier pour reprendre des études. Quelle a été la première personne à qui tu en as parlé ?
## Conclusion
Merci d’avoir partagé cette histoire. On se retrouve dans quinze jours pour un nouvel épisode.`),
 parseNotes(`# Point d’équipe
## Bilan
? Où en sommes-nous ?
= Prototype prêt pour les essais
La première version du prototype est prête. Nous avons maintenant besoin de retours sur les situations qui posent encore problème.
## Décision
? Qui s’occupe des tests ?
Je propose que chacun anime une séance et que nous mettions nos observations en commun vendredi.`)
]
const books=examples.map((notes,i)=>({notes,favorite:i===0,kind:i,order:0}))
const art=[['talk','#f9e1d6','#a3371c'],['board','#f3e9d3','#865510'],['mic','#e1eae2','#406449'],['file','#e5e9eb','#435964']]
function duration(notes){
 const words=notes.entries.reduce((a,b)=>a+b.words.length,0)
 const pauses=notes.entries.flatMap(s=>s.cues||[]).reduce((total,c)=>total+(c.pause||0),0)
 const seconds=Math.ceil(words*60/prefs.speed+pauses)
 return seconds<60?seconds+' s':Math.floor(seconds/60)+' min '+String(seconds%60).padStart(2,'0')+' s'
}
function info(notes){
 const count=notes.entries.length
 return count+(count===1?' section':' sections')
}
function tidy(text){return text.toLowerCase().normalize('NFD').replace(/\p{M}/gu,'')}
function recordRow(book){
 const {notes}=book
 const row=node('div','record')
 const link=node('button','docLink')
 const thumb=node('span','thumb')
 const [key,tint,shade]=art[book.kind]
 thumb.style.setProperty('--tint',tint)
 thumb.style.setProperty('--shade',shade)
 thumb.append(icon(key))
 const details=node('span','docInfo')
 details.append(node('strong','',notes.title),node('small','',info(notes)+' · '+notes.entries.reduce((a,b)=>a+b.words.length,0)+' mots'))
 link.append(thumb,details)
 const excerpt=node('span','cardExcerpt',notes.entries[0].body)
 link.append(excerpt)
 link.title='Préparer « '+notes.title+' »'
 link.onclick=()=>openDraft(book)
 const star=node('button','fav')
 star.title=book.favorite?'Retirer des favoris':'Ajouter aux favoris'
 star.setAttribute('aria-label',star.title+' · '+notes.title)
 star.setAttribute('aria-pressed',String(book.favorite))
 star.append(icon('star'))
 star.onclick=()=>{book.favorite=!book.favorite;render()}
 const run=node('button','run')
 run.title='Configurer la session · '+notes.title
 run.setAttribute('aria-label',run.title)
 run.append(icon('play'))
 run.onclick=()=>configure(book)
 row.append(link,node('span','duration',duration(notes)),star,run)
 return row
}
function render(){
 renderFolders()
 const titles={all:'Bibliothèque',star:'Favoris',recent:'Récents'}
 for(const b of document.querySelectorAll('[data-filter]'))b.setAttribute('aria-pressed',String(activeFilter===b.dataset.filter))
 const term=tidy($('find').value.trim())
 $('shelfTitle').textContent=titles[activeFilter]??activeFilter.slice(7)
 const items=books.filter(b=>(activeFilter==='all'||(activeFilter==='star'?b.favorite:activeFilter==='recent'?b.order>0:b.folder===activeFilter.slice(7)))&&tidy([b.notes.title,...b.notes.entries.flatMap(e=>[e.name,e.body,e.preview,...e.questions])].join(' ')).includes(term))
 const sorted=items.sort((a,b)=>b.order-a.order)
 const hero=running||sorted[0]
 $('featured').hidden=activeFilter!=='all'||!!term||!hero||(!running&&$('records').classList.contains('cards'))
 if(hero){
  $('featureLabel').textContent=running?'En pause · '+sections[$('section').selectedIndex].name:hero.order?'Dernière ouverture':'Exemple de session'
  const notes=running?currentNotes:hero.notes
  $('featureTitle').textContent=notes.title
  $('featureTitle').title=notes.title
  $('featureMeta').textContent=info(notes)+'　·　'+duration(notes)+' de lecture'
  $('featureRun').title=running?'Reprendre la lecture':'Configurer la session'
  $('featureRun').replaceChildren(icon('play'),$('featureRun').title)
  $('featureRun').onclick=()=>running?resumeReading():configure(hero)
 }
 if($('sortBy').value==='name')sorted.sort((a,b)=>a.notes.title.localeCompare(b.notes.title,'fr'))
 if($('sortBy').value==='duration')sorted.sort((a,b)=>a.notes.entries.reduce((n,s)=>n+s.words.length,0)-b.notes.entries.reduce((n,s)=>n+s.words.length,0))
 $('groupHeading').textContent=term?'Résultats':activeFilter==='all'?'Tous les documents':'Documents'
 $('records').replaceChildren(...sorted.map(recordRow))
 if(!sorted.length)$('records').append(node('p','muted',term?'Aucune note correspondante.':activeFilter==='star'?'Clique sur une étoile dans la bibliothèque pour retrouver tes favoris ici.':'Ouvre un document pour le retrouver ici.'))
}
$('sortBy').onchange=render
$('find').oninput=render
for(const b of document.querySelectorAll('[data-filter]'))b.onclick=()=>{
 activeFilter=b.dataset.filter;$('find').value='';render()
}
function closeMenu(){
 $('quick').hidden=true
 $('menuMark').setAttribute('aria-expanded','false')
}
function clearSheets(){
 for(const d of document.querySelectorAll('dialog[open]'))d.close()
 closeMenu()
 $('panel').hidden=true
}
function sheet(id){
 if(!$(id).open)$(id).showModal()
}
function library(){
 leaveFirst()
 document.body.classList.remove('testing')
 $('lab').hidden=true
 $('inquiry').hidden=true
 $('dialogue').hidden=true
 clearTalk()
 document.body.classList.remove('asking')
 stop();clearSheets()
 if(island.hidden)$('view').click()
 if(!document.body.classList.contains('home')){
  activeFilter='all'
  $('find').value=''
  document.querySelector('.shelf').scrollTop=0
 }
 document.body.classList.add('home')
 render()
}
$('endSession').onclick=()=>{
 liveThread=newThread()
 running=null
 setBookmark(null);present(null)
 library()
}
function resumeReading(){
 clearSheets()
 document.body.classList.remove('home')
 state(0);layout()
}
function openDraft(book,index=0){
 stop();clearSheets();editRecord=book
 if(book)book.order=++stamp
 sheet('prep')
 review(structuredClone(book.notes),index)
}
function commit(){
 if(!editRecord||editRecord.unsaved){
  editRecord={favorite:false,kind:3}
  books.unshift(editRecord)
 }
 editRecord.folder=$('folderName').value.trim()
 editRecord.notes=structuredClone(draft)
 delete editRecord.notes.folder
 editRecord.order=++stamp
 render()
 return editRecord
}
$('keep').onclick=()=>{
 if(!validateDraft())return
 commit();activeFilter='all';$('find').value='';library()
}
$('apply').onclick=()=>{if(validateDraft())configure(commit(),selected)}
$('prep').addEventListener('close',render)
$('deskFile').onchange=async e=>{
 const file=e.target.files[0]
 if(!file)return
 e.target.value=''
 try{
  const notes=parseNotes(await file.text())
  openDraft({notes,kind:3,favorite:false,unsaved:true})
 }catch(error){
  $('importReason').textContent=error.message
  sheet('importError')
 }
}
function configure(book,index=0){
 stop();clearSheets()
 sessionRecord=book
 $('sessionTitle').textContent=book.notes.title
 $('startSection').replaceChildren(...book.notes.entries.map((s,i)=>new Option(s.name,i)))
 $('startSection').selectedIndex=index
 $('readMode').value='manual'
 $('remote').disabled=!book.notes.entries.some(s=>s.questions.length)
 $('remote').checked=false
 resetAccessSheet()
 $('pace').value=prefs.speed
 sessionOptions()
 sheet('session')
}
function sessionOptions(){
 const type=$('readMode').value,remote=$('remote').checked
 $('launch').disabled=!canPresent()
 $('paceWrap').hidden=type!=='auto'
 $('paceText').textContent=$('pace').value+' mots/min'
 $('sessionHelp').textContent=({manual:'Molette ou flèches pour avancer. Espace pour lire ou faire une pause.',auto:'La lecture démarre dès l’ouverture et s’arrête en fin de section.',speech:'Utilise « Ma voix » pour simuler une transcription. Le micro reste coupé.'})[type]+($('remote').disabled?' Ajoute une question à tes notes pour tester les suggestions.':'')
}
$('pace').oninput=sessionOptions
bindAccess()
$('backPrep').onclick=()=>openDraft(sessionRecord,$('startSection').selectedIndex)
function syncControls(){
 $('ai').hidden=$('model').hidden=!conversation
 $('voice').hidden=!voiceMode&&!conversation
 $('ai').disabled=!enabled
 $('model').setAttribute('aria-pressed',String(enabled))
 $('model').textContent=enabled?'Suggestions activées':'Suggestions désactivées'
}
$('launch').onclick=()=>{
 if(!canPresent())return
 running=sessionRecord
 running.order=++stamp
 voiceMode=$('readMode').value==='speech'
 conversation=$('remote').checked
 enabled=conversation
 readingSpeed=$('readMode').value==='auto'?+$('pace').value:prefs.speed
 rows=prefs.rows; width=prefs.width
 syncControls()
 clearSheets()
 document.body.classList.remove('home')
 installDocument(running.notes,$('startSection').selectedIndex)
 layout()
 if($('readMode').value==='auto')$('play').click()
}
$('tryExample').onclick=()=>openDraft(books.find(b=>b.kind===0))
$('menuMark').onclick=()=>{
 if(!$('quick').hidden){closeMenu();return}
 $('endSession').hidden=!running
 $('quickTitle').textContent=running?currentNotes.title:books[0].notes.title
 $('continue').replaceChildren(icon('play'),running?'Retrouver la session':'Configurer une session')
 $('quick').hidden=false
 $('menuMark').setAttribute('aria-expanded','true')
}
document.addEventListener('pointerdown',e=>{if(!e.target.closest('#quick,#menuMark'))closeMenu()})
for(const b of document.querySelectorAll('[data-go]'))b.onclick=()=>{
 const to=b.dataset.go
 closeMenu()
 if(to==='library')library()
 else if(to==='continue')running?resumeReading():configure(books[0])
 else if(to==='import'){$('importError').close();$('deskFile').click()}
 else if(to==='new')chooseTemplate()
 else{stop();$('panel').hidden=true;sheet(to)}
}
for(const b of document.querySelectorAll('.closeSheet'))b.onclick=()=>b.closest('dialog').close()
document.addEventListener('keydown',e=>{
 if(document.querySelector('dialog[open]'))return
 if(!$('quick').hidden&&e.key==='Escape'){closeMenu();$('menuMark').focus();return}
 if(e.target.closest('input,select,textarea')||e.altKey||e.metaKey||e.ctrlKey||island.hidden)return
 if(document.body.classList.contains('home')){
  if(e.key==='/'){e.preventDefault();$('find').focus()}
  return
 }
 if(e.key==='ArrowRight'||e.key==='ArrowLeft'){
  e.preventDefault();step(e.key==='ArrowRight'?1:-1)
 }
 if(e.code==='Space'&&!e.target.closest('button')){
  e.preventDefault();$('play').click()
 }
})
const rehearsalSource="# Entretien professionnel\n\n## Mon parcours {#parcours}\n? Pouvez-vous vous présenter ?\n= Cinq ans de développement, du premier croquis à la mise en ligne\n[[jeu:Regarde la caméra]]Je suis développeur depuis <mark>cinq ans</mark>. [[pause:1]]Ce que j’aime, c’est accompagner un projet du premier croquis à la <mark>mise en ligne</mark>.\n\n## Mon rôle {#role}\n? Quel était votre rôle ?\n[[jeu:Ralentis]]J’ai accompagné trois développeurs dans la refonte de notre application mobile. [[pause:2]]Mon rôle était de <mark>simplifier le parcours</mark> de nos clients."
function route(){
 if(island.hidden)$('view').click()
 library()
 const [page,look]=location.hash.slice(1).split('-')
 if(['light','dark','auto'].includes(look)){prefs.appearance=look;syncLook()}
 setCards(page==='cartes')
 if(['installation','bienvenue'].includes(page)){beginFirst(page);return}
 if(page==='suggestions'||page==='contexte'){
  running={notes:parseNotes(source),kind:0,unsaved:true}
  conversation=true;voiceMode=true;enabled=true;syncControls()
  resumeReading();installDocument(running.notes,0);show(7)
  if(page==='contexte')startTalk();else startQuestions()
  return
 }
 if(page==='suivi'){
  running={notes:parseNotes(source),kind:0,unsaved:true}
  conversation=false;voiceMode=true;enabled=false;syncControls()
  resumeReading();installDocument(running.notes,0)
  startLab()
  return
 }
 if(page==='modeles')chooseTemplate()
 if(page==='reperes'||page==='repetition'){
  const demo={notes:parseNotes(rehearsalSource),kind:0,unsaved:true}
  openDraft(demo)
  if(page==='repetition')$('rehearse').click()
  return
 }
 if(page==='markdown')openDraft(books[0])
 if(page==='preparation'){
  const sample=books.find(b=>b.kind===0)
  openDraft(sample,Math.min(2,sample.notes.entries.length-1))
 }
 if(['session','micro','appel','indisponible','activation'].includes(page))accessDemo(page)
 if(page==='reglages')sheet('settings')
 if(page==='decouvrir')sheet('tour')
 if(page==='lecture'||page==='menu'){
  running=books.find(b=>b.kind===0)
  conversation=true;enabled=true;syncControls()
  resumeReading();installDocument(running.notes,0)
  const q=sections[2]?.q?2:sections.findIndex(s=>s.q)
  $('question').value=q
  if(q>=0)present(q)
  if(page==='menu')$('menuMark').click()
 }
}
window.addEventListener('hashchange',route)
function setCards(cards){
 $('records').classList.toggle('cards',cards)
 $('cardView').setAttribute('aria-pressed',String(cards))
 $('listView').setAttribute('aria-pressed',String(!cards))
 render()
}
$('listView').onclick=()=>setCards(false)
$('cardView').onclick=()=>setCards(true)
function renderFolders(){
 const folders=[...new Set(books.map(b=>b.folder).filter(Boolean))].sort()
 if(activeFilter.startsWith('folder:')&&!folders.includes(activeFilter.slice(7)))activeFilter='all'
 $('folderOptions').replaceChildren(...folders.map(f=>new Option(f,f)))
 $('foldersList').replaceChildren(...folders.map(f=>{
  const button=node('button')
  button.title=f
  button.dataset.filter='folder:'+f
  button.append(icon('folder'),node('span','',f))
  button.onclick=()=>{activeFilter=button.dataset.filter;$('find').value='';render()}
  return button
 }))
}
let templateIndex=0
function templateKind(){return templateIndex?templateIndex-1:3}
function templateNotes(){
 if(templateIndex)return structuredClone(examples[templateIndex-1])
 return parseNotes('# Mon document\n## Introduction\nÉcris ton texte ici.')
}
function chooseTemplate(){
 templateIndex=0
 const choices=['Page blanche','Entretien','Présentation','Podcast','Réunion']
 $('choices').replaceChildren(...choices.map((title,i)=>{
  const button=node('button')
  button.append(icon(i?art[i-1][0]:'file'),node('strong','',title),node('small','',i?info(examples[i-1]):'Création libre'))
  button.setAttribute('aria-pressed',String(!i))
  button.onclick=()=>{
   templateIndex=i
   for(const b of $('choices').children)b.setAttribute('aria-pressed',String(b===button))
  }
  return button
 }))
 sheet('templates')
}
document.querySelector('.closeTemplates').onclick=()=>$('templates').close()
$('startVisual').onclick=()=>{
 const notes=templateNotes()
 if(!templateIndex){notes.title='';notes.entries[0].words=[];notes.entries[0].body=''}
 openDraft({notes,kind:templateKind(),unsaved:true,folder:activeFilter.startsWith('folder:')?activeFilter.slice(7):''})
 $('docTitle').select()
}
route()

function readingStyle(minimal){
 island.classList.toggle('mono',minimal)
 $('colored').setAttribute('aria-pressed',String(!minimal))
 $('minimal').setAttribute('aria-pressed',String(minimal))
 align()
}
$('colored').onclick=()=>readingStyle(false)
$('minimal').onclick=()=>readingStyle(true)
const options=new URLSearchParams(location.search)
readingStyle(options.get('style')!=='color')
if(window.parent!==window&&options.get('study')==='1'){
 document.body.classList.add('study')
 document.documentElement.classList.add('slow')
 island.inert=true
 window.addEventListener('message',e=>{
  if(e.source!==window.parent||e.data?.type!=='prompt-study')return
  const {word,playing}=e.data
  if(!Number.isInteger(word)||word<0||word>list.length)return
  show(word)
  $('play').textContent=playing?'Ⅱ':'▶'
  if(playing)pulse()
 })
 parent.postMessage({type:'prompt-ready',count:list.length,
  delays:list.map((_,index)=>[...$('words').querySelectorAll('.breathing')].filter(c=>+c.dataset.index===index).reduce((sum,c)=>sum+Number(c.dataset.pause)*1000,0))},'*')
}
