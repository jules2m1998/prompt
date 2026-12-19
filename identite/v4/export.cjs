const fs=require('node:fs'),path=require('node:path')
const concepts=require('./formes.js')
for(const c of concepts){
 const root=path.join(__dirname,'calques',c.id+'-'+c.slug)
 fs.mkdirSync(root,{recursive:true})
 function save(file,body){
  fs.writeFileSync(path.join(root,file+'.svg'),'<svg xmlns="http://www.w3.org/2000/svg" width="1024" height="1024" viewBox="0 0 1024 1024">'+body+'</svg>\n')
 }
 save('00-fond','<defs><linearGradient id="bg" x2="0" y2="1"><stop stop-color="'+c.bg[0]+'"/><stop offset="1" stop-color="'+c.bg[1]+'"/></linearGradient></defs><path fill="url(#bg)" d="M0 0H1024V1024H0Z"/>')
 c.parts.forEach(([name,color,d],i)=>save('0'+(i+1)+'-'+name,'<path fill="'+color+'" d="'+d+'"/>'))
}
function srgb(c){
 return 'extended-srgb:'+c.slice(1).match(/../g).map(x=>(parseInt(x,16)/255).toFixed(5)).join(',')+',1.00000'
}
for(const c of concepts){
 const slug=c.id+'-'+c.slug
 const root=path.join(__dirname,'IconComposer',slug+'.icon')
 const assets=path.join(root,'Assets')
 fs.mkdirSync(assets,{recursive:true})
 const groups=c.parts.map(([name,color,d],i)=>{
  const file='0'+(i+1)+'-'+name+'.svg'
  fs.copyFileSync(path.join(__dirname,'calques',slug,file),path.join(assets,file))
  return {name,layers:[{name,'image-name':file,'glass':true}],shadow:{kind:'neutral',opacity:0.28},translucency:{enabled:true,value:0.65}}
 })
 const doc={fill:{'automatic-gradient':srgb(c.bg[0])},groups:groups.reverse(),'supported-platforms':{squares:'shared'}}
 fs.writeFileSync(path.join(root,'icon.json'),JSON.stringify(doc,null,2))
}
for(const [id,key] of [['S1','profils'],['S2','koi'],['S3','colibri']]){
 const root=path.join(__dirname,'IconComposer',id+'-'+key+'.icon')
 const assets=path.join(root,'Assets')
 fs.mkdirSync(assets,{recursive:true})
 fs.copyFileSync('art/'+key+'.png',path.join(assets,key+'.png'))
 const doc={fill:{'solid':srgb('#fce8ce')},groups:[{name:'Encre',layers:[{name:key,'image-name':key+'.png',glass:false,position:{scale:id==='S2'?0.95:id==='S3'?0.885:0.82,'translation-in-points':[0,0]}}]}],'supported-platforms':{squares:'shared'}}
 fs.writeFileSync(path.join(root,'icon.json'),JSON.stringify(doc,null,2))
}
