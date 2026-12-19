const el=id=>document.getElementById(id)
const slides=[
 ['PORTFOLIO　 /　 01','Mon\nparcours','DÉVELOPPEMENT　 /　 WEB & MOBILE','Je suis développeur full-stack depuis cinq ans','et je suis spécialisé dans la conception d’applications','web et mobiles.','8 / 32'],
 ['PROJET　 /　 02','Refonte\nmobile','RECHERCHE　 /　 DESIGN','J’ai accompagné une équipe de trois développeurs','dans la refonte de notre','application mobile.','8 / 30']
]
const views={
 appel:['Appel sans partage','Avatar de démonstration','Aucune présentation partagée','Dans cet exemple, les caméras sont coupées. Chacun voit l’avatar de l’autre. Les notes restent sur ton Mac.'],
 fenetre:['Fenêtre du diaporama','Diaporama seul','Choisis la fenêtre du diaporama dans ton outil d’appel.','Ici, seule la présentation est transmise. Avant un vrai appel, vérifie le résultat sur un deuxième appareil.'],
 bureau:['Tout le bureau','Notes potentiellement visibles','Ton interlocuteur pourrait lire tes notes.','Le bureau entier peut inclure Prompt et ses suggestions. Masque Prompt avant de partager ou choisis seulement le diaporama.']
}
let mode,page=0,asked=false,hidden=false,expanded=false,pinned=false
const mine=el('mine'),other=el('other')
mine.append(el('desk').content.cloneNode(true))
const slide=el('slide').content.firstElementChild.cloneNode(true)
mine.querySelector('.localSlide').append(slide)
function avatar(you){
 const tile=document.createElement('div')
 tile.className='tile'+(you?' you':'')
 tile.innerHTML=you?'<strong>JM</strong><em>Jules · caméra coupée</em>':'<strong>CL</strong><em>Camille · caméra coupée</em>'
 return tile
}
mine.querySelector('.meeting').append(avatar(false))
const hint=mine.querySelector('.suggestion')
function share(){
 if(mode==='bureau'){
  const copy=mine.cloneNode(true)
  copy.removeAttribute('id')
  copy.inert=true
  other.replaceChildren(copy)
 }else if(mode==='fenetre')other.replaceChildren(slide.cloneNode(true))
 else other.replaceChildren(avatar(true))
}
function answer(){
 hint.setAttribute('aria-expanded',String(expanded||pinned))
 hint.querySelector('span').textContent=expanded||pinned?'À deux semaines du lancement, notre fournisseur a annoncé un retard. J’ai proposé de livrer le parcours principal en premier, puis les fonctions secondaires.':'Retard du fournisseur, priorité au parcours principal'
 if(mode==='bureau')share()
}
hint.onpointerenter=e=>{if(e.pointerType==='mouse'){expanded=true;answer()}}
hint.onpointerleave=()=>{expanded=false;answer()}
hint.onclick=()=>{pinned=!pinned;answer()}
hint.title='Survole pour lire · Clique pour épingler'
function render(){
 const [local,remote,title,detail]=views[mode]
 const [folio,name,foot,past,next,accent,counter]=slides[page]
 document.body.classList.toggle('second',page===1)
 mine.classList.toggle('call',mode==='appel')
 slide.querySelector('.folio').textContent=folio
 slide.querySelector('.title').textContent=name
 slide.querySelector('.foot').textContent=foot
 mine.querySelector('.notes').innerHTML='<span>'+past+'</span> '+next+' <b>'+accent+'</b>'
 mine.querySelector('.top small').textContent=counter
 mine.querySelector('.floating').hidden=hidden
 hint.hidden=!asked
 el('page').textContent='Diapo '+(page+1)+' / 2'
 el('prev').disabled=page===0
 el('next').disabled=page===1
 document.querySelector('.pages').hidden=mode==='appel'
 el('ask').textContent=asked?'Retirer la suggestion':'Simuler une question'
 el('ask').disabled=hidden
 el('ask').setAttribute('aria-pressed',String(asked))
 el('hide').textContent=hidden?'Réafficher Prompt · H':'Masquer Prompt · H'
 el('localState').textContent=hidden?'Prompt masqué':local
 const masked=mode==='bureau'&&hidden
 el('otherState').textContent=masked?'Bureau sans le panneau':remote
 el('headline').textContent=masked?'Prompt est masqué. Le bureau reste partagé.':title
 el('detail').textContent=masked?'Les autres fenêtres et notifications peuvent rester visibles. Arrête le partage avant de réafficher tes notes.':detail
 document.querySelector('aside').classList.toggle('warn',mode==='bureau')
 el('badge').textContent=mode==='bureau'?'!':'i'
 el('safe').hidden=mode!=='bureau'
 for(const button of document.querySelectorAll('[data-mode]'))button.setAttribute('aria-pressed',String(mode===button.dataset.mode))
 answer()
 if(mode!=='bureau')share()
}
function route(){
 const [scene,look,question]=location.hash.slice(1).split('-')
 mode=Object.hasOwn(views,scene)?scene:'fenetre'
 const dark=look?look==='dark':matchMedia('(prefers-color-scheme: dark)').matches
 document.documentElement.classList.toggle('dark',dark)
 el('theme').textContent=dark?'Mode clair':'Mode sombre'
 asked=question==='question'
 if(!asked)expanded=pinned=false
 render()
}
function navigate(scene,dark=document.documentElement.classList.contains('dark')){
 location.hash=scene+'-'+(dark?'dark':'light')+(asked?'-question':'')
}
for(const b of document.querySelectorAll('[data-mode]'))b.onclick=()=>navigate(b.dataset.mode)
el('safe').onclick=()=>navigate('fenetre')
el('theme').onclick=()=>navigate(mode,!document.documentElement.classList.contains('dark'))
el('prev').onclick=el('next').onclick=()=>{page=1-page;render()}
el('ask').onclick=()=>{
 asked=!asked;expanded=pinned=false
 history.replaceState(null,'','#'+mode+'-'+(document.documentElement.classList.contains('dark')?'dark':'light')+(asked?'-question':''))
 render()
}
el('hide').onclick=()=>{hidden=!hidden;expanded=pinned=false;render()}
document.addEventListener('keydown',e=>{
 if(e.repeat||e.altKey||e.ctrlKey||e.metaKey)return
 if(e.key.toLowerCase()==='h')el('hide').click()
 if(mode!=='appel'&&e.key==='ArrowRight')el('next').click()
 if(mode!=='appel'&&e.key==='ArrowLeft')el('prev').click()
})
window.onhashchange=route
route()
