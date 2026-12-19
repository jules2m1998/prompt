const {chromium}=require('playwright')
const assert=require('node:assert/strict')
const url=require('node:url').pathToFileURL(require('node:path').resolve('prototype/index.html')).href
;(async()=>{
 const browser=await chromium.launch({channel:'chrome',headless:true})
 try{
 const p=await browser.newPage({viewport:{width:868,height:985}})
 const errors=[]
 p.on('pageerror',e=>{errors.push(e.message);console.log(e.message)})
 p.setDefaultTimeout(9000)
 const choose=i=>p.locator('#queries button').nth(i).click()
 const shot=async name=>{await p.waitForTimeout(550);await p.screenshot({path:'docs/apercus/questions/'+name+'.png',fullPage:true})}
 for(const theme of ['light','dark']){
  await p.goto('about:blank')
  await p.goto(url+'#suggestions-'+theme)
  await p.waitForSelector('#inquiry')
  await shot(theme)
  const pos=await p.innerText('#counter')
  for(const [i,name] of ['Difficulté','Présentation','Projet marquant','Motivation',null,null,null,null].entries()){
   await choose(i)
   assert.equal(await p.isVisible('#suggestion'),!!name,i+' '+await p.innerText('#verdict'))
   if(name)assert((await p.innerText('#verdict')).includes(name))
   assert.equal(await p.innerText('#counter'),pos)
  }
  await choose(5);await shot('absence-'+theme)
  await p.fill('#utterance','Comment avez-vous surmonté cet obstacle ?')
  await p.press('#utterance','Enter')
  assert((await p.innerText('#verdict')).includes('Difficulté'))
  await p.hover('#peek');await shot('survol-'+theme)
  assert.equal(await p.innerText('#asked'),'Comment avez-vous surmonté cet obstacle ?')
  await p.click('#promote')
  assert.equal(await p.inputValue('#section'),'2')
  await p.click('#resume')
  assert.equal(await p.innerText('#counter'),pos)
  await choose(0)
  await p.check('#partial')
  await p.selectOption('#origin','reader')
  await p.uncheck('#partial')
  assert.equal(await p.innerText('#counter'),pos)
  assert.match(await p.innerText('#verdict'),/Ta voix/)
  await p.click('#inquiry a')
  await p.waitForSelector('#homeWindow')
 }
 assert.deepEqual(errors,[])
 console.log('Questions OK')
 }finally{await browser.close()}
})()
