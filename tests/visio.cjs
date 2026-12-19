const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const url=require('node:url').pathToFileURL(require('node:path').resolve('visio.html')).href
;(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true})
 try{
 const p=await browser.newPage({viewport:{width:1340,height:855}})
 p.setDefaultTimeout(4000)
 const errors=[]
 p.on('pageerror',e=>{errors.push(e.message);console.log(e.message)})
 const scene=async mode=>{await p.click('[data-mode='+mode+']');await p.waitForSelector('[data-mode='+mode+'][aria-pressed=true]')}
 for(const look of ['light','dark']){
 const shot=async name=>{await p.waitForTimeout(380);await p.screenshot({path:'docs/apercus/visio/'+name+'-'+look+'.png',fullPage:true})}
 await p.goto('about:blank')
 await p.goto(url+'#fenetre-'+look+'-question')
 await shot('fenetre')
 assert(!await p.isVisible('#other .notes'))
 await p.hover('#mine .suggestion')
 assert(!await p.isVisible('#other .suggestion'))
 await p.click('#mine .suggestion')
 await scene('bureau')
 assert(await p.isVisible('#other .notes'))
 assert.match(await p.innerText('#other .suggestion'),/secondaires/)
 await shot('bureau')
 await p.keyboard.press('h')
 assert(!await p.isVisible('#other .notes'))
 assert(!await p.isVisible('#mine .suggestion'))
 await shot('masque')
 await p.click('#safe')
 await p.waitForSelector('#other>.slide')
 assert(!await p.isVisible('#mine .notes'))
 await p.click('#next')
 assert(!await p.isVisible('#mine .notes'))
 await p.keyboard.press('h')
 assert.match(await p.innerText('#other .title'),/Refonte/)
 assert(!await p.isVisible('#other .notes'))
 await scene('appel')
 await shot('appel')
 assert(!await p.isVisible('#other .slide'))
 assert(await p.isVisible('#other .tile'))
 await p.click('#ask')
 assert(!await p.isVisible('#mine .suggestion'))
 }
 for(const width of [868,390]){
  await p.setViewportSize({width,height:920})
  await scene('fenetre')
  assert(await p.evaluate(()=>document.documentElement.scrollWidth<=innerWidth))
 }
 assert.deepEqual(errors,[])
 console.log('Visio OK')
 }finally{await browser.close()}
})()
