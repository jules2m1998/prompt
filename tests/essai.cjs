const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const url=require('node:url').pathToFileURL(require('node:path').resolve('prototype/index.html')).href
;(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true})
 try{
 const p=await browser.newPage({viewport:{width:868,height:985}})
 const errors=[]
 p.on('pageerror',e=>errors.push(e.message))
 p.setDefaultTimeout(15000)
 for(const theme of ['light','dark']){
  await p.goto('about:blank')
  await p.goto(url+'#suivi-'+theme)
  await p.waitForSelector('#island.mono')
  await p.waitForTimeout(800)
  await p.screenshot({path:'docs/apercus/suivi/'+theme+'.png',fullPage:true})
  for(const [index,expected] of [19,8,8,8,8,25,8].entries()){
   await p.locator('#cases button').nth(index).click()
   assert.equal(await p.innerText('#counter'),expected+' / 32')
  }
  await p.click('#restart')
  await p.fill('#transcript','Je suis développeur full stack depuis 5 ans')
  await p.selectOption('#speaker','remote')
  await p.click('#testVoice')
  assert.equal(await p.innerText('#counter'),'1 / 32')
  await p.selectOption('#speaker','reader')
  await p.click('#testVoice')
  assert.equal(await p.innerText('#counter'),'8 / 32')
  await p.click('#lab a')
  await p.waitForSelector('#homeWindow')
 }
 assert.deepEqual(errors,[])
 console.log('Simulation OK')
 }finally{await browser.close()}
})()
