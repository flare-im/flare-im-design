import { createRequire } from 'node:module';
import assert from 'node:assert/strict';
const { chromium } = createRequire(process.argv[2])('@playwright/test');
const browser = await chromium.launch({ args: ['--use-fake-device-for-media-stream','--use-fake-ui-for-media-stream'] });
try {
 const context = await browser.newContext({ permissions:['microphone'], viewport:{width:1024,height:768} });
 const page = await context.newPage();
 await page.goto('http://127.0.0.1:5173/embed/composer-frame');
 const mic=page.getByRole('button',{name:'语音',exact:true});
 const row=page.locator('.composer-voice-inline');
 const pause=row.getByRole('button',{name:'暂停录音',exact:true});
 await mic.click();
 await page.locator('.voice-cue.is-hint').waitFor();
 assert.equal(await row.count(),0);
 await mic.press('Enter');
 await pause.waitFor();
 assert.equal(await page.locator('.composer-field').isVisible(),false);
 const metrics=await row.locator('button:not(.voice-record)').evaluateAll(nodes=>nodes.map(n=>({bg:getComputedStyle(n).backgroundColor,border:getComputedStyle(n).borderWidth,icon:n.querySelector('svg').getBoundingClientRect().width})));
 assert.equal(metrics.length,2);
 assert(metrics.every(x=>x.bg==='rgba(0, 0, 0, 0)' && x.border==='0px' && x.icon===20));
 assert.equal(await pause.locator('svg').evaluate(icon=>icon.getBoundingClientRect().width),20);
 async function pauseAndPlay(time) {
   await row.getByText(time,{exact:true}).waitFor();
   await pause.click();
   await row.locator('audio').waitFor({state:'attached'});
   await row.getByRole('button',{name:'试听 / 暂停试听',exact:true}).click();
   await page.waitForFunction(()=>document.querySelector('.composer-voice-inline audio')?.currentTime>0);
 }
 await pauseAndPlay('0:01');
 await row.getByRole('button',{name:'继续录音',exact:true}).click();
 await pauseAndPlay('0:02');
 await page.setViewportSize({width:390,height:844});
 assert(await row.evaluate(n=>n.scrollWidth<=n.clientWidth),'mobile voice row must fit');
 await page.getByRole('button',{name:'返回键盘并删除录音',exact:true}).click();
 await row.getByRole('button',{name:'删除录音',exact:true}).click();
 await row.waitFor({state:'detached'});
 await mic.press('Space');
 await pause.waitFor();
 assert.equal(await page.locator('audio').count(),0);
 assert.equal(await row.locator('time').textContent(),'0:00');
 console.log('PASS: bare 20px icons, real Chromium capture/pause/preview/resume, mobile fit, keyboard clears recording');
} finally { await browser.close(); }
