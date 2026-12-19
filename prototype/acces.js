// Démonstration locale. Aucun appel aux API audio ou aux réglages de macOS.
const access={mic:'ask',call:'ask',mode:'manual',retry:false}
const macIssues={
 waiting:['Les suggestions se préparent','Le modèle local n’est pas encore prêt. Tu peux commencer ta présentation et réessayer plus tard.'],
 off:['Les suggestions sont en pause','Apple Intelligence est désactivé. Pour utiliser les suggestions, active-le dans Réglages Système, puis réessaie.'],
 device:['Suggestions indisponibles sur ce Mac','Ce Mac ne prend pas en charge le modèle local nécessaire aux suggestions.'],
 language:['Suggestions indisponibles dans cette langue','Le modèle local ne prend pas en charge la langue de cette session.'],
 transcript:['La voix est indisponible','La transcription locale ne fonctionne pas pour cette session. Tu peux lire avec les flèches ou choisir le défilement automatique.']
}
function canPresent(){
 const mode=$('readMode').value,remote=$('remote').checked
 return $('grant').hidden&&(!(mode==='speech'||remote)||(access.mic==='yes'&&$('mockMac').value!=='transcript'))&&
  (!remote||($('mockMac').value==='ready'&&access.call==='yes'&&$('headset').checked&&$('agreed').checked))
}
function resetAccessSheet(){
 access.mode='manual'
 $('headset').checked=$('agreed').checked=false
 $('mockAccess').open=false
 access.retry=false
 $('grant').hidden=true
 $('sessionMain').hidden=false
 $('accessStatus').hidden=true
}
function accessHome(message=''){
 access.retry=false
 $('grant').hidden=true
 $('sessionMain').hidden=false
 $('mockAccess').open=false
 $('accessStatus').textContent=message
 $('accessStatus').hidden=!message
 $('session').scrollTop=0
 sessionOptions()
}
function cancelAccess(message=''){
 $('remote').checked=false
 $('readMode').value=access.mode
 $('agreed').checked=$('headset').checked=false
 accessHome(message)
}
function askAccess(symbol,label,title,desc,info,yes,onYes,no,onNo,checks=false){
 access.retry=false
 $('sessionMain').hidden=true
 $('grant').hidden=false
 $('mockAccess').open=false
 $('grantSymbol').replaceChildren(icon(symbol))
 $('grantLabel').textContent=label
 $('grantTitle').textContent=title
 $('grantDesc').textContent=desc
 $('grantInfo').textContent=info
 $('audioCheck').hidden=!checks
 $('grantYes').textContent=yes
 $('grantYes').onclick=onYes
 $('grantYes').disabled=checks&&!($('headset').checked&&$('agreed').checked)
 $('grantNo').textContent=no
 $('grantNo').onclick=onNo
 $('launch').disabled=true
 $('session').scrollTop=0
 if($('session').open)$('grantTitle').focus({preventScroll:true})
}
function fallbackAccess(title,desc,temporary=false){
 const voice=access.mode==='speech'
 const label=voice?'le suivi vocal':access.mode==='auto'?'le défilement automatique':'la lecture manuelle'
 const info=voice?'Le suivi vocal reste actif. Tes notes et ta section de départ sont conservées.':'Tes notes et ta section de départ sont conservées.'
 askAccess(voice?'mic':'file','Prompt',title,desc,info,'Continuer avec '+label,
  ()=>{cancelAccess(title+' · Sans suggestions.');$('launch').click()},
  temporary?'Réessayer':'Retour aux réglages de la session',()=>{
   if(!temporary)return cancelAccess(title+'. Tu peux réessayer depuis cette fenêtre.')
   if($('mockMac').value!=='waiting')return startAccess()
   $('grantDesc').textContent='Les suggestions sont toujours indisponibles. Tu peux commencer sans elles.'
   $('grantInfo').textContent=info
   $('grantTitle').focus()
  })
 access.retry=temporary
}
function permissionAccess(kind){
 const mic=kind==='mic'
 const name=mic?'au micro':'au son de l’appel'
 const refuse=()=>{
  access[kind]='no'
  if(mic&&access.mode==='speech')access.mode='manual'
  fallbackAccess(mic?'Micro désactivé':'Suggestions désactivées',
   'Pour autoriser l’accès '+name+', ouvre Réglages Système → Confidentialité et sécurité → '+(mic?'Microphone.':'Enregistrement de l’écran et de l’audio système.'))
 }
 if(access[kind]==='no')return refuse()
 const tracking=$('readMode').value==='speech'
 askAccess(mic?'mic':'talk','Autorisation macOS simulée',
  mic?'Autoriser l’accès au micro ?':'Autoriser le son de l’appel ?',
  mic?(tracking?'Prompt suit les mots que tu prononces et fait défiler tes notes à ton rythme.':'Prompt utilise ta voix pour comprendre à quoi ton interlocuteur fait référence.'):'Prompt utilise le son de l’application d’appel pour repérer les questions et retrouver un passage de tes notes.',
  mic?'Ta voix est transcrite sur ce Mac. Aucun enregistrement audio n’est conservé.':'L’accès à l’audio système peut inclure d’autres sons. Le traitement reste sur ce Mac.',
  'Autoriser',()=>{access[kind]='yes';startAccess()},'Refuser',refuse)
}
function startAccess(){
 const remote=$('remote').checked,mode=$('readMode').value,mac=$('mockMac').value
 if(!remote&&mode!=='speech'){access.mode=mode;return accessHome()}
 if(mac==='transcript'||(remote&&mac!=='ready')){
  if(mac==='transcript'&&access.mode==='speech')access.mode='manual'
  return fallbackAccess(...macIssues[mac],mac==='waiting')
 }
 if(remote&&(!$('headset').checked||!$('agreed').checked)){
  return askAccess('talk','Suggestions','Une question, un extrait de tes notes',
   'Pendant l’appel, Prompt te propose un passage sous le prompteur. Ta lecture reste en place.',
   'Les deux voix sont transcrites sur ce Mac. Seules les dix dernières minutes restent en mémoire, puis tout est effacé à l’arrêt.',
   'Continuer',startAccess,'Pas maintenant',()=>cancelAccess(),true)
 }
 if(access.mic!=='yes')return permissionAccess('mic')
 if(remote&&access.call!=='yes')return permissionAccess('call')
 access.mode=mode
 accessHome(remote?'Suggestions prêtes · Le son de l’appel et ton micro seront utilisés au lancement.': 'Suivi vocal prêt · Le micro sera utilisé au lancement.')
}
function bindAccess(){
 $('readMode').oninput=()=>{
  if($('remote').checked)access.mode=$('readMode').value
  startAccess()
 }
 $('remote').onchange=()=>{
  if(!$('remote').checked)$('headset').checked=$('agreed').checked=false
  startAccess()
 }
 for(const k of ['headset','agreed'])$(k).oninput=()=>{$('grantYes').disabled=!($('headset').checked&&$('agreed').checked)}
 $('session').addEventListener('cancel',e=>{
  if(!$('grant').hidden){e.preventDefault();cancelAccess()}
 })
 $('mockReset').onclick=()=>{
  access.mic=access.call='ask'
  access.mode='manual'
  cancelAccess('Accès simulés réinitialisés.')
 }
 $('mockMac').onchange=()=>{
  if($('mockMac').value==='ready'&&access.retry){
   $('mockAccess').open=false
   $('grantDesc').textContent='Le modèle local est prêt. Choisis « Réessayer » pour configurer les suggestions.'
   return
  }
  if($('remote').checked||$('readMode').value==='speech')startAccess()
 }
}
function accessDemo(page){
 if(page!=='session'){
  access.mic=access.call='ask'
  $('mockMac').value='ready'
 }
 configure(books[0])
 if(page==='activation'||page==='session')return
 $('readMode').value='speech'
 if(page!=='micro'){
  access.mic='yes'
  access.mode='speech'
  $('remote').checked=true
  if(page==='indisponible')$('mockMac').value='waiting'
 }
 startAccess()
}
