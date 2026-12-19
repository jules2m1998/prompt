// Prompter Markdown. The readable body is kept separately from its display tokens.
function parseNotes(text){
 const lines=text.replace(/^\uFEFF/,'').replace(/\r\n?/g,'\n').split('\n')
 const entries=[],ids=new Set()
 let title='',entry
 function finish(){
  if(!entry)return
  Object.assign(entry,decodeStyles(entry.body.join('\n').trim()))
  if(!entry.body.trim())throw Error('Réponse manquante pour « '+entry.name+' » (ligne '+entry.line+').')
  entry.words=entry.body.match(/\S+/g)
  entry.q=entry.questions[0]||''
 }
 lines.forEach((raw,index)=>{
  const line=raw.trim(),n=index+1
  function fail(reason){throw Error('Ligne '+n+' — '+reason)}
  if(!line){if(entry?.body.length)entry.body.push('');return}
  if(!title){
   if(!/^#\s+\S/.test(line))fail('Le titre du document est introuvable.')
   title=line.slice(1).trim()
   return
  }
  if(/^#(\s|$)/.test(line))fail('Un seul titre de document est autorisé.')
  if(/^##(\s|$)/.test(line)){
   finish()
   const heading=line.slice(2).trim()
   const match=heading.match(/\{#([a-z][a-z0-9-]*)\}$/)
   const name=match?heading.slice(0,match.index).trim():heading
   if(!name||name.includes('{#'))fail('Le nom de cette section est incomplet ou incorrect.')
   const id=match?.[1]
   if(id&&ids.has(id))fail('Identifiant déjà utilisé — '+id)
   if(id)ids.add(id)
   entry={name,id,line:n,questions:[],preview:'',body:[]}
   entries.push(entry)
   return
  }
  if(!entry)fail('La première réponse doit appartenir à une section.')
  if(/^[?=](\s|$)/.test(line)){
   const value=line.slice(1).trim()
   if(!value||entry.body.length||entry.preview)fail('Place les questions puis un seul aperçu avant la réponse. Chaque ligne doit être renseignée.')
   if(line[0]==='?')entry.questions.push(value)
   else entry.preview=value
  }else entry.body.push(raw)
 })
 finish()
 if(!entries.length)throw Error('Ajoute au moins une section et une réponse.')
 entries.forEach((section,i)=>{
  if(!section.id){
   let id='section-'+(i+1)
   while(ids.has(id))id+='-bis'
   section.id=id;ids.add(id)
  }
 })
 return {title,entries}
}
function formatNotes({title,entries}){
 return ['# '+title,...entries.map(s=>[
  '## '+s.name+' {#'+s.id+'}',...s.questions.map(q=>'? '+q),
  ...(s.preview?['= '+s.preview]:[]),encodeStyles(s)
 ].join('\n'))].join('\n\n')+'\n'
}

// One style mask per UTF-16 unit, matching browser selection offsets.
function decodeStyles(source){
 const tokens=source.match(/\[\[(?:pause:(?:0\.5|1|2)|jeu:[^\]\n]{1,32})\]\]|<\/?mark>|\\[\\*_<#[?=]|\*\*|\*|_|<\/?u>|[^\\*_<[]+|[\s\S]/g)||[]
 const bits={'**':1,'*':2,'_':2,'<u>':4,'</u>':4}
 const pending=new Map(),paired=new Set()
 tokens.forEach((token,i)=>{
  if(!bits[token])return
  const key=token==='</u>'?'<u>':token
  if(token!=='<u>'&&pending.has(key)){
   paired.add(pending.get(key));paired.add(i);pending.delete(key)
  }else if(token!=='</u>')pending.set(key,i)
 })
 let mask=0,body=''
 const styles=[],cues=[]
 tokens.forEach((t,i)=>{
  if(t==='<mark>'){mask|=8;return}
  if(t==='</mark>'){mask&=7;return}
  if(t.startsWith('[[')){
   const value=t.slice(2,-2)
   cues.push({at:body.length,...(value.startsWith('pause:')?{pause:Number(value.slice(6))}:{note:value.slice(4)})})
   return
  }
  if(paired.has(i)){mask^=bits[t];return}
  const value=t.length===2&&t.startsWith('\\')?t.slice(1):t
  body+=value
  for(let j=0;j<value.length;j++)styles.push(mask)
 })
 return {body,styles,cues}
}
function encodeStyles({body,styles=[],cues=[]}){
 let out='',open=[]
 const syntax=[['**','**'],['_','_'],['<u>','</u>'],['<mark>','</mark>']]
 let ci=0
 for(let i=0;i<=body.length;i++){
  const mask=i===body.length?0:styles[i]||0
  const next=[0,1,2,3].filter(k=>mask&(1<<k))
  let common=0
  while(common<open.length&&open[common]===next[common])common++
  for(let j=open.length-1;j>=common;j--)out+=syntax[open[j]][1]
  for(let j=common;j<next.length;j++)out+=syntax[next[j]][0]
  open=next
  while(cues[ci]?.at===i){
   const c=cues[ci++]
   out+='[['+(c.pause?'pause:'+c.pause:'jeu:'+c.note)+']]'
  }
  if(i<body.length)out+=(/[\\*_<[]/.test(body[i])?'\\':'')+body[i]
 }
 return out.replace(/^([ \t]*)(?=##?(?:\s|$)|[?=](?:\s|$))/gm,'$1\\')
}
function paintText(root,text,styles=[],cues=[]){
 const nodes=[]
 let ci=0
 for(let i=0;i<=text.length;){
  while(cues[ci]?.at===i)nodes.push(cueNode(cues[ci++]))
  if(i===text.length)break
  const start=i,mask=styles[i]||0
  while(i<text.length&&i!==cues[ci]?.at&&(styles[i]||0)===mask)i++
  let n=document.createTextNode(text.slice(start,i))
  for(const [bit,tag] of [[8,'mark'],[4,'u'],[2,'i'],[1,'b']]){
   if(mask&bit){
    const accent=bit===8&&root.id==='bodyText'
    const wrap=document.createElement(accent?'font':tag)
    if(accent)wrap.color='#c85810'
    wrap.append(n);n=wrap
   }
  }
  nodes.push(n)
 }
 root.replaceChildren(...nodes)
}
