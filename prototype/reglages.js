// Isolated sample, never moves the current document's cursor.
const demoText='Je suis développeur depuis cinq ans. Ce que j’aime, c’est accompagner un projet du premier croquis à la mise en ligne. Pour la refonte de notre application mobile, nous avons commencé par observer les utilisateurs. Ce travail nous a aidés à repérer les étapes qui les ralentissaient. Avec mon équipe, nous avons ensuite simplifié le parcours principal. Aujourd’hui, je voudrais vous montrer comment cette expérience a changé notre façon de travailler.'
const sampleTokens=demoText.split(' ').map((text,i)=>{
 const token=document.createElement('span')
 token.textContent=text
 if([4,5,18,19,20].includes(i))token.className='stress'
 $('typeSample').append(token,' ')
 return token
})
let samplePos=3,sampleTimer=null
function paintSample(){
 const step=Math.round(prefs.size*1.4)
 sampleTokens.forEach((t,i)=>t.classList.toggle('spoken',i<samplePos))
 const active=sampleTokens[Math.min(samplePos,sampleTokens.length-1)]
 const shift=Math.min(active.offsetTop-sampleTokens[0].offsetTop,Math.max(0,$('typeSample').offsetHeight-step*prefs.rows))
 $('typeSample').style.transform='translateY(-'+shift+'px)'
 $('previewCount').textContent=Math.min(samplePos+1,sampleTokens.length)+' / '+sampleTokens.length
}
function refreshPreview(){
 if(!$('settings').open)return
 const stage=$('previewFrame'),panel=$('previewIsland'),step=Math.round(prefs.size*1.4)
 const height=65+step*prefs.rows
 const scale=Math.min(.86,(stage.clientWidth-30)/940,Math.max(125,Math.min(310,innerHeight*.38))/height)
 panel.style.width=prefs.width+'px'
 panel.style.transform='translateX(-50%) scale('+scale+')'
 stage.style.height=Math.max(210,Math.round(height*scale)+65)+'px'
 $('previewClip').style.height=step*prefs.rows+'px'
 Object.assign($('typeSample').style,{fontSize:prefs.size+'px',lineHeight:step+'px',fontFamily:$('read').style.fontFamily})
 paintSample()
}
function sampleRun(play){
 clearInterval(sampleTimer)
 sampleTimer=null
 if(play){
  if(samplePos===sampleTokens.length){samplePos=0;paintSample()}
  sampleTimer=setInterval(()=>{
   samplePos++
   paintSample()
   if(samplePos===sampleTokens.length)sampleRun(false)
  },60000/prefs.speed)
 }
 $('samplePlay').textContent=play?'Ⅱ　Pause':samplePos===sampleTokens.length?'↻　Relire':'▶　Lire l’exemple'
 $('samplePlay').setAttribute('aria-pressed',String(play))
}
function resetSample(){sampleRun(false);samplePos=0;refreshPreview()}
function refreshTempo(){if(sampleTimer)sampleRun(true)}
$('samplePlay').onclick=()=>sampleRun(!sampleTimer)
$('sampleReset').onclick=resetSample
$('settings').addEventListener('close',()=>{sampleRun(false);$('morePrefs').open=false})
new MutationObserver(refreshPreview).observe($('settings'),{attributes:true,attributeFilter:['open']})
window.addEventListener('resize',refreshPreview)
