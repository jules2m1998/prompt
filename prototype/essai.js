const scenarios=[
 ['Mots sautés',0,'Je suis développeur depuis 5 ans et je travaille sur des applications web et mobiles.'],
 ['Hésitation',0,'Je suis… euh, je suis développeur full stack depuis cinq ans.'],
 ['Répétition',7,'Je suis développeur full stack depuis cinq ans.'],
 ['Interruption',7,'Vous êtes spécialisé dans la conception d’applications web et mobiles ?', 'remote'],
 ['Reformulation',7,'Mon métier consiste à créer des logiciels pour les téléphones.'],
 ['Reprise',18,'J’aime travailler avec les équipes produit.'],
 ['Silence',7,'']
]
function startLab(){
 document.body.classList.add('testing')
 $('lab').hidden=false
 $('cases').replaceChildren(...scenarios.map(([label],i)=>{
  const b=node('button','',label)
  b.onclick=()=>scenario(i)
  return b
 }))
 scenario(0)
}
function clearCase(){
 for(const b of $('cases').children)b.setAttribute('aria-pressed','false')
}
function scenario(index){
 const [,start,text,source='reader']=scenarios[index]
 clearCase()
 $('cases').children[index].setAttribute('aria-pressed','true')
 $('section').selectedIndex=0
 load();show(start)
 $('speaker').value=source
 $('transcript').value=text
 testPassage()
}
function testPassage(){
 stop();state(0)
 const entry=sections[$('section').selectedIndex]
 const before=pos
 const decision=follow(entry.words,pos,{source:$('speaker').value,text:$('transcript').value})
 if(decision.position!==before){pulse();show(decision.position)}
 const out=$('outcome')
 const count=pos-before
 const summary=node('strong','',count?'Avance de '+count+' mots':'Position conservée')
 out.replaceChildren(summary,node('p','muted',decision.reason))
 if(count){
  const line=node('div','evidence')
  for(let i=before;i<pos;i++){
   const hit=decision.indices.includes(i)
   line.append(node('span',hit?'hit':'skip',entry.words[i]),' ')
  }
  out.append(line,node('small','muted','En couleur, les mots retrouvés. En gris, les mots franchis sans correspondance.'))
 }
}
$('restart').onclick=()=>{
 stop();show(0);clearCase()
 $('outcome').textContent='Retour au début de la section. Teste la transcription ci-dessus.'
}
$('transcript').oninput=$('speaker').onchange=()=>{
 clearCase()
 $('outcome').textContent='Le prochain essai partira de ta position actuelle.'
}
$('testVoice').onclick=()=>{clearCase();testPassage()}
new ResizeObserver(([entry])=>{
 if(document.body.classList.contains('testing'))document.querySelector('main').style.setProperty('--panelHeight',entry.contentRect.height+'px')
}).observe($('island'))
