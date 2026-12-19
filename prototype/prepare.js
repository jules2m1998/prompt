// Keep edits separate from the running session until the user applies them.
let draft,selected,readVersion=0
function refreshSample(){
 const entry=draft.entries[selected]
 $('wordCount').textContent=entry.words.length+(entry.words.length===1?' mot':' mots')
 const text=previewFor(entry)
 $('sampleText').textContent=text
 $('previewNote').textContent=entry.preview?'Aperçu personnalisé · '+text.length+' caractères':'Extrait automatique · modifie-le pour le personnaliser.'
 $('useExcerpt').disabled=!entry.preview
}
function selectEntry(index){
 selected=index
 const entry=draft.entries[index]
 for(const [i,b] of Array.from($('items').children).entries())b.setAttribute('aria-current',String(i===index))
 $('moveUp').disabled=index===0
 $('moveDown').disabled=index===draft.entries.length-1
 $('removeSection').disabled=draft.entries.length===1
 $('heading').value=entry.name
 $('questions').value=entry.questions.join('\n')
 paintText($('bodyText'),entry.body,entry.styles,entry.cues)
 $('bodyText').scrollTop=0
 $('editPreview').value=previewFor(entry)
 refreshSample()
}
function review(notes,index=0){
 draft=notes
 $('feedback').textContent=''
 $('docTitle').value=notes.title
 $('folderName').value=notes.folder??editRecord?.folder??''
 const n=notes.entries.length
 $('stats').textContent=n+(n===1?' section':' sections')
 $('items').replaceChildren(...notes.entries.map((s,i)=>{
  const b=document.createElement('button')
  b.dataset.order=String(i+1).padStart(2,'0')
  b.textContent=s.name
  b.onclick=()=>selectEntry(i)
  return b
 }))
 selectEntry(index)
 $('items').children[index].scrollIntoView({block:'nearest',inline:'nearest'})
}
$('prepare').onclick=()=>{
 editRecord=running
 stop()
 $('panel').hidden=true
 $('prep').showModal()
 const draftNotes=running?.notes||currentNotes
 const index=sections[suggested??$('section').selectedIndex].id
 review(structuredClone(draftNotes),Math.max(0,draftNotes.entries.findIndex(s=>s.id===index)))
}
$('editPreview').oninput=e=>{
 draft.entries[selected].preview=e.target.value.trim()
 refreshSample()
}
$('editPreview').onblur=()=>{
 if(!$('editPreview').value.trim())$('editPreview').value=previewFor(draft.entries[selected])
}
$('useExcerpt').onclick=()=>{
 draft.entries[selected].preview=''
 selectEntry(selected)
}
$('importNotes').onclick=()=>$('file').click()
$('file').onchange=async e=>{
 const file=e.target.files[0]
 if(!file)return
 e.target.value=''
 const version=++readVersion
 try{
  const notes=parseNotes(await file.text())
  if(version===readVersion){editRecord=null;review(notes)}
 }catch(error){
  if(version===readVersion)$('feedback').textContent=error.message
 }
}
$('download').onclick=()=>{
 if(!validateDraft())return
 const a=document.createElement('a')
 a.href=URL.createObjectURL(new Blob([formatNotes(draft)],{type:'text/markdown;charset=utf-8'}))
 a.download=draft.title.replace(/[^\p{L}\d_-]+/gu,'-').slice(0,70)+'.prompt.md'
 a.click()
 setTimeout(()=>URL.revokeObjectURL(a.href),30000)
}
$('cancel').onclick=()=>$('prep').close()
$('prep').onclose=()=>{readVersion++}
function installDocument(notes,index){
 currentNotes=structuredClone(notes)
 sections=currentNotes.entries
 fillMenus()
 $('section').selectedIndex=index
 const questionIndex=Array.from($('question').options).findIndex(o=>+o.value===index)
 if(questionIndex>=0)$('question').selectedIndex=questionIndex
 $('said').value=sections[index].words.slice(0,10).join(' ')
 setBookmark(null)
 present(null)
 load()
 state(0)
}

function validateDraft(){
 try{
  if(!draft.title.trim())throw Error('Donne un titre au document.')
  for(const [i,s] of draft.entries.entries()){
   if(!s.name.trim()||!s.body.trim()||/\{#/.test(s.name)){
    selectEntry(i)
    throw Error('Vérifie le titre et le texte de la section '+(i+1)+'.')
   }
  }
  const parsed=parseNotes(formatNotes(draft))
  if(parsed.entries.length!==draft.entries.length)throw Error('Vérifie les marqueurs de section.')
  parsed.folder=$('folderName').value.trim()
  draft=parsed
  $('feedback').textContent=''
  return true
 }catch(error){$('feedback').textContent=error.message;return false}
}
$('docTitle').oninput=e=>draft.title=e.target.value
$('folderName').oninput=e=>draft.folder=e.target.value
$('heading').oninput=e=>{
 draft.entries[selected].name=e.target.value
 $('items').children[selected].textContent=e.target.value||'Sans titre'
}
$('bodyText').oninput=e=>{
 const entry=draft.entries[selected]
 Object.assign(entry,readEditor(e.target))
 entry.words=entry.body.match(/\S+/g)||[]
 if(!entry.preview)$('editPreview').value=previewFor(entry)
 refreshSample()
}
$('questions').oninput=e=>{
 const entry=draft.entries[selected]
 entry.questions=e.target.value.split('\n').map(q=>q.trim()).filter(Boolean)
 entry.q=entry.questions[0]||''
}
$('addSection').onclick=()=>{
 const entries=draft.entries
 let n=entries.length+1
 while(entries.some(s=>s.id==='section-'+n))n++
 entries.push({id:'section-'+n,name:'Nouvelle section',questions:[],q:'',body:'',words:[],preview:''})
 review(draft,entries.length-1)
 $('heading').select()
}
for(const [id,step] of [['moveUp',-1],['moveDown',1]]){
 $(id).onclick=()=>{
  const target=selected+step
  const [item]=draft.entries.splice(selected,1)
  draft.entries.splice(target,0,item)
  review(draft,target)
 }
}
$('removeSection').onclick=()=>{
 if(draft.entries.length<2||!confirm('Retirer cette section du brouillon ?'))return
 draft.entries.splice(selected,1)
 review(draft,Math.min(selected,draft.entries.length-1))
}

function readEditor(root){
 let body=''
 const styles=[],cues=[]
 function add(text,mask){
  body+=text.replace(/\u00a0/g,' ')
  for(let i=0;i<text.length;i++)styles.push(mask)
 }
 function visit(n,mask){
  if(n.nodeType===3){add(n.data,mask);return}
  if(n.nodeName==='BR'){if(n.nextSibling||n.previousSibling)add('\n',mask);return}
  if(n.dataset?.cue){
   cues.push({at:body.length,...(n.dataset.pause?{pause:Number(n.dataset.pause)}:{note:n.dataset.cue})})
   return
  }
  if(n.nodeName==='MARK'||n.color?.toLowerCase()==='#c85810'||n.style?.color==='rgb(200, 88, 16)')mask|=8
  const flags={B:1,STRONG:1,I:2,EM:2,U:4}
  mask|=flags[n.nodeName]||0
  if(n.style?.fontWeight==='bold'||Number(n.style?.fontWeight)>=600)mask|=1
  if(n.style?.fontStyle==='italic')mask|=2
  if(n.style?.textDecorationLine.includes('underline'))mask|=4
  let block=false
  for(const c of n.childNodes){
   const nextBlock=['DIV','P'].includes(c.nodeName)
   if(c.previousSibling&&(nextBlock||block))add('\n',0)
   visit(c,mask)
   block=nextBlock
  }
 }
 visit(root,0)
 return {body,styles,cues}
}
const writing=$('bodyText')
function syncFormats(){
 const selection=getSelection()
 const inEditor=writing.contains(selection.anchorNode)
 for(const b of $('formats').querySelectorAll('button')){
  const command=b.dataset.edit
  if(['bold','italic','underline'].includes(command))
   b.setAttribute('aria-pressed',String(inEditor&&document.queryCommandState(command)))
 }
}
document.addEventListener('selectionchange',syncFormats)
$('formats').onmousedown=e=>e.preventDefault()
$('formats').onclick=e=>{
 const command=e.target.closest('button')?.dataset.edit
 if(!command)return
 writing.focus()
 document.execCommand(command,false)
 syncFormats()
}
writing.onpaste=e=>{
 e.preventDefault()
 document.execCommand('insertText',false,e.clipboardData.getData('text/plain'))
}
writing.ondrop=e=>e.preventDefault()
writing.onkeydown=e=>{
 if((e.metaKey||e.ctrlKey)&&!e.altKey){
  const command={b:'bold',i:'italic',u:'underline'}[e.key.toLowerCase()]
  if(command){e.preventDefault();document.execCommand(command,false);syncFormats()}
 }
}

function cueNode(c,reading=false){
 const el=document.createElement('span')
 el.contentEditable='false'
 el.className='cue '+(c.pause?'breathing':'stage')
 el.dataset.cue=c.note||'Pause'
 if(c.pause)el.dataset.pause=c.pause
 el.textContent=c.pause?'Ⅱ '+String(c.pause).replace('.',',')+' s':'◇ '+c.note
 if(!reading)el.title='Modifier ou retirer'
 return el
}
let targetCue,storedRange,pauseLength
function openCue(pause,target=null){
 targetCue=target
 const selection=getSelection()
 if(target) {
  storedRange=document.createRange()
  storedRange.selectNode(target)
 }else if(selection.rangeCount&&writing.contains(selection.anchorNode)){
  storedRange=selection.getRangeAt(0).cloneRange()
  storedRange.collapse(!pause)
 }else{
  storedRange=document.createRange();storedRange.selectNodeContents(writing);storedRange.collapse(false)
 }
 $('cueHeading').textContent=pause?'Pause de respiration':'Indication de prise de parole'
 $('noteChoices').hidden=pause
 $('pauseChoices').hidden=!pause
 $('directionText').value=target?.dataset.cue||'Regarde la caméra'
 $('confirmCue').textContent=target?'Modifier':'Ajouter'
 $('deleteCue').hidden=!target
 pauseLength=Number(target?.dataset.pause||1)
 function refresh(){
  for(const b of $('pauseChoices').children)b.setAttribute('aria-pressed',String(+b.value===pauseLength))
 }
 $('pauseChoices').replaceChildren(...[0.5,1,2].map(t=>{
  const b=node('button','',String(t).replace('.',',')+' s');b.value=t
  b.onclick=()=>{pauseLength=t;refresh()}
  return b
 }))
 refresh()
 $('presets').replaceChildren(...['Souris','Ralentis','Regarde la caméra','Change de diapo'].map(label=>{
  const b=node('button','',label)
  b.onclick=()=>{$('directionText').value=label}
  return b
 }))
 $('cueDialog').showModal()
 if(!pause)$('directionText').select()
}
function placeCue(remove){
 const pause=!$('pauseChoices').hidden
 const note=$('directionText').value.trim().replaceAll(']','）')
 if(!remove&&!pause&&!note)return $('directionText').focus()
 $('cueDialog').close()
 writing.focus()
 const selection=getSelection()
 selection.removeAllRanges();selection.addRange(storedRange)
 if(remove)document.execCommand('delete')
 else document.execCommand('insertHTML',false,cueNode(pause?{pause:pauseLength}:{note}).outerHTML)
 writing.dispatchEvent(new Event('input'))
}
$('confirmCue').onclick=()=>placeCue(false)
$('deleteCue').onclick=()=>placeCue(true)
$('cancelCue').onclick=()=>$('cueDialog').close()
$('directionText').onkeydown=e=>{if(e.key==='Enter')placeCue(false)}
$('delivery').onmousedown=e=>e.preventDefault()
$('breath').onclick=()=>openCue(true)
$('direction').onclick=()=>openCue(false)
writing.onclick=e=>{
 const cue=e.target.closest('.cue')
 if(cue)openCue(!!cue.dataset.pause,cue)
}
$('stress').onclick=()=>{
 const sel=getSelection()
 if(!sel.rangeCount||sel.isCollapsed||!writing.contains(sel.anchorNode)){
  $('feedback').textContent='Sélectionne les mots à accentuer dans ton discours.'
  return
 }
 $('feedback').textContent=''
 const ancestor=sel.getRangeAt(0).commonAncestorContainer
 const active=(ancestor.nodeType===3?ancestor.parentElement:ancestor).closest('font[color="#c85810"],mark')
 document.execCommand('foreColor',false,active?'#010101':'#c85810')
}
$('rehearse').onclick=()=>{
 if(!validateDraft())return
 configure(commit(),selected)
 $('readMode').value='manual'
 $('launch').click()
}
