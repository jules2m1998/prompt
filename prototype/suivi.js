// Prototype de suivi lexical. Une entrée correspond à une transcription stabilisée.
const fillers=new Set('euh hum bon bah ben'.split(' '))
const common=new Set('je j un une le la les de des du dans que qui qu et ou au a sur par nous vous mon ma il elle pas pour avec ce ca cette ces est suis ont sont depuis notre votre ai mais donc alors aussi comme'.split(' '))
function tokens(text){
 return text.toLowerCase().normalize('NFD').replace(/\p{M}/gu,'')
  .split(/[^a-z0-9]+/).filter(t=>t&&!fillers.has(t))
  .map(t=>t==='5'?'cinq':t.length>4?t.replace(/s$/,''):t)
}
function match(words,text,start){
 const heard=tokens(text).slice(-60),refs=[]
 words.slice(start,start+40).forEach((word,k)=>{
  for(const t of tokens(word))refs.push({t,i:start+k})
 })
 // Chercher plusieurs points de départ. Une reprise ne doit pas viser
 // automatiquement la dernière occurrence d’une expression répétée.
 const candidates=[]
 for(let first=0;first<refs.length;first++){
  const head=refs[first]
  let h=heard.indexOf(head.t)
  if(h<0||head.i-start>12)continue
  const hits=[head]
  for(let r=first+1;r<refs.length;r++){
   const ref=refs[r]
   if(ref.i-hits.at(-1).i>6)break
   const next=heard.indexOf(ref.t,h+1)
   if(next<0||next-h>8)continue
   h=next;hits.push(ref)
  }
  const anchors=hits.filter(({t})=>t.length>=3&&!common.has(t))
  const score=new Set(anchors.map(x=>x.t)).size
  if(score<2||new Set(hits.map(x=>x.i)).size<3)continue
  const end=anchors.at(-1).i
  if(end-start>12&&score<3)continue
  if(hits.length/(end-head.i+1)<0.4)continue
  candidates.push({end,score,indices:[...new Set(hits.filter(x=>x.i<=end).map(x=>x.i))]})
 }
 candidates.sort((a,b)=>b.score-a.score||b.indices.length-a.indices.length||a.end-b.end)
 const best=candidates[0]
 if(!best)return {end:-1,score:0,indices:[]}
 return best
}
function follow(words,start,{text,source='reader',stable=true,revision=0},currentRevision=0){
 const hold=reason=>({position:start,reason,indices:[]})
 if(revision!==currentRevision)return hold('La position a été corrigée depuis cette transcription.')
 if(source!=='reader')return hold('La voix de l’interlocuteur ne déplace pas tes notes.')
 if(!stable)return hold('La transcription est encore provisoire.')
 if(!text.trim())return hold('Le silence laisse le texte en place.')
 const result=match(words,text,start)
 if(result.end<0)return hold('Trop peu de mots concordent devant le curseur.')
 return {position:result.end+1,indices:result.indices,reason:'Dernier mot reconnu dans les notes : « '+words[result.end]+' ».'}
}
