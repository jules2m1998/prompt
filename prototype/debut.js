// Parcours fictif du premier lancement. Aucun accès au système.
let firstBook=null,firstInstalled=false
function leaveFirst(){
 $('debut').hidden=true
 $('firstBar').hidden=true
 document.body.classList.remove('firstRead')
 $('firstText').value=''
 $('firstStart').disabled=true
 firstBook=null
}
function firstScreen(id){
 $('debut').hidden=false
 for(const el of $('debut').children)if(el.id)el.hidden=el.id!==id
 $('debut').scrollTop=0
 if(id==='firstPaste')$('firstText').focus()
}
function beginFirst(page){
 firstInstalled=false
 $('copyPrompt').textContent='Installer Prompt'
 $('installHint').textContent='Glisse Prompt dans Applications ou utilise le bouton ci-dessous.'
 firstScreen(page==='installation'?'firstInstall':'firstWelcome')
}
function copyFirst(){
 if(firstInstalled){firstScreen('firstWelcome');return}
 firstInstalled=true
 $('copyPrompt').textContent='Ouvrir Prompt'
 $('installHint').textContent='Prompt est prêt dans Applications.'
 $('copyPrompt').focus()
}
$('copyPrompt').onclick=copyFirst
$('dragApp').ondragstart=e=>e.dataTransfer.setData('text/plain','Prompt.app')
$('dropApp').ondragover=e=>{e.preventDefault();$('dropApp').classList.add('over')}
$('dropApp').ondragleave=()=>$('dropApp').classList.remove('over')
$('dropApp').ondrop=e=>{
 e.preventDefault();$('dropApp').classList.remove('over')
 if(!firstInstalled&&e.dataTransfer.getData('text/plain')==='Prompt.app')copyFirst()
}
$('firstOwn').onclick=$('firstReplace').onclick=()=>firstScreen('firstPaste')
$('firstBack').onclick=()=>firstScreen('firstWelcome')
$('firstFile').onclick=()=>$('deskFile').click()
$('deskFile').addEventListener('change',()=>{if(!$('debut').hidden)library()},{capture:true})
$('firstText').oninput=()=>$('firstStart').disabled=!$('firstText').value.trim()
$('firstStart').onclick=()=>{
 const body=$('firstText').value.trim()
 if(body)readFirst({title:'Mes notes',entries:[{name:'Mes notes',id:'notes',body,styles:[],cues:[],questions:[],q:'',preview:'',words:body.split(/\s+/)}]})
}
$('firstTry').onclick=()=>readFirst(parseNotes(rehearsalSource.split('## Mon rôle')[0]))
$('firstRepeat').onclick=()=>readFirst(firstBook.notes)
$('firstLibrary').onclick=libraryFirst
function libraryFirst(){
 if(firstBook?.notes.title==='Mes notes'){
  books.unshift({notes:firstBook.notes,kind:3,favorite:false,order:++stamp,folder:''})
  activeFilter='all'
  $('find').value=''
 }
 library()
}
function readFirst(notes){
 running=firstBook={notes,kind:0,unsaved:true}
 voiceMode=conversation=enabled=false
 syncControls()
 $('debut').hidden=true
 $('firstBar').hidden=false
 document.body.classList.add('firstRead')
 readingStyle(true)
 resumeReading()
 installDocument(notes,0)
 state(2)
 void island.offsetWidth
 state(0)
 updateFirstBar()
}
function updateFirstBar(){
 if($('firstBar').hidden)return
 const done=pos===list.length,playing=$('play').textContent==='Ⅱ'
 $('firstPlay').textContent=done?'Relire':playing?'Pause':pos?'Reprendre':'Lire'
 $('firstTip').textContent=done?'Fin du texte':playing?'Espace pour faire une pause':pos?'Utilise les flèches pour ajuster ta position.':'Espace pour lire · ← → pour avancer à ton rythme'
}
new MutationObserver(updateFirstBar).observe($('play'),{childList:true})
new MutationObserver(updateFirstBar).observe($('counter'),{childList:true})
$('firstPlay').onclick=()=>{$('play').click();$('firstPlay').blur()}
$('firstDone').onclick=()=>{
 stop();clearSheets()
 running=null
 $('firstBar').hidden=true
 document.body.classList.remove('firstRead')
 document.body.classList.add('home')
 $('firstLibrary').textContent=firstBook.notes.title==='Mes notes'?'Ajouter à la bibliothèque':'Ouvrir la bibliothèque'
 $('finishHint').textContent=firstBook.notes.title==='Mes notes'?'La bibliothèque de démonstration conserve ton texte le temps de cet onglet.':'Prêt à essayer avec tes propres notes ?'
 $('firstReplace').textContent=firstBook.notes.title==='Mes notes'?'Modifier mon texte':'Utiliser mon texte'
 firstScreen('firstFinish')
}
