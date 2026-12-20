#!/usr/bin/env node
'use strict';
// Exercise the shipped Flutter controls, using the accessibility tree and real
// pointer events. Never attach to a saved profile or contact a remote backend.
const fs = require('node:fs');
const path = require('node:path');
const assert = require('node:assert/strict');
const {parseArgs} = require('node:util');

function options(args) {
  const {values} = parseArgs({args, options: {
    url: {type: 'string'}, output: {type: 'string'}, isolated: {type: 'boolean'},
    'source-commit': {type: 'string'}
  }});
  const url = new URL(values.url);
  assert(values.isolated && url.protocol === 'http:' && url.port &&
    ['localhost','127.0.0.1','[::1]'].includes(url.hostname) &&
    !url.username && !url.password && !url.search && !url.hash && url.pathname === '/',
    'Use --isolated with a loopback HTTP root and an explicit port');
  assert.match(values['source-commit'] || '', /^[0-9a-f]{40}$/);
  const out = path.resolve(values.output);
  const root = path.resolve(__dirname, '../build');
  const rel = path.relative(root, out);
  assert(rel && !rel.startsWith('..') && !path.isAbsolute(rel), 'Use a new folder under build');
  let dir = root;
  for (const part of ['', ...rel.split(path.sep)]) {
    dir = path.join(dir, part);
    if (fs.existsSync(dir)) assert(!fs.lstatSync(dir).isSymbolicLink(), 'Output links are unsafe');
  }
  fs.mkdirSync(out,{recursive:true});
  assert(fs.readdirSync(out).every(f=>f === 'runner.log'), 'Previous evidence must be preserved');
  return {origin:url.origin,out,sourceCommit:values['source-commit']};
}

// A release build checks its public update catalog after selecting a role.
// Remote services are not used in this profile. Block even these exact
// requests and exempt only Chromium's resulting blocked-by-client message.
const offlineRequests = new Map([
  ['https://accounts.google.com/gsi/client','googleIdentity'],
  ['https://api.github.com/repos/Mich369/Oculum/releases/tags/oculum-downloads','updateCatalog'],
  ['https://fonts.gstatic.com/s/notosanssymbols/v43/rP2up3q65FkAtHfwd-eIS2brbDN6gxP34F9jRRCe4W3gfQ8gb_VFRkzrbQ.woff2','notoSymbols'],
  ['https://fonts.gstatic.com/s/notosanssc/v37/k3kCo84MPvpLmixcA63oeAL7Iqp5IZJF9bmaG9_FnYkldv7JjxkkgFsFSSOPMOkySAZ73y9ViAt3acb8NexQ2w.109.woff2','notoSC'],
  ['https://fonts.gstatic.com/s/notosanstc/v36/-nFuOG829Oofr2wohFbTp9ifNAn722rq0MXz76Cy_C8mrWSt1KeqzFVoizG-KdWhyhvKuGOf8EUcrq3YKp7nxxk.112.woff2','notoTC'],
  ['https://fonts.gstatic.com/s/notosanshk/v32/nKKF-GM_FYFRJvXzVXaAPe97P1KHynJFP716qHB--oD7kYrUzT7-NvA3pTohjc3XVtNXX8A7gG1LO2KAPAw.112.woff2','notoHK'],
  ['https://fonts.gstatic.com/s/notosansjp/v53/-F6jfjtqLzI2JPCgQBnw7HFyzSD-AsregP8VFBEj756wwr4v0qHnANADNsISRDl2PRkiiWsg.107.woff2','notoJP']
]);

function monitor(ctx, page, origin, blocked) {
  const errors = [];
  page.on('pageerror',()=>errors.push('pageerror'));
  page.on('console',m=>{
    const service=offlineRequests.get(m.location().url);
    if (service && blocked[service] && m.type()==='error' &&
        /^Failed to load resource: net::ERR_BLOCKED_BY_CLIENT(?:\.Inspector)?$/.test(m.text())) return;
    if (m.type()==='error' || /A RenderFlex overflowed|EXCEPTION CAUGHT BY|Unhandled Exception/i.test(m.text())) {
      errors.push('console-' + m.type());
    }
  });
  page.on('response',r=>{if (!r.ok() && r.status()>=400) errors.push('http-'+r.status());});
  page.on('requestfailed',r=>{
    if (new URL(r.url()).origin === origin && r.failure()?.errorText !== 'net::ERR_ABORTED')
      errors.push('local-resource');
  });
  return {errors,install:async()=>{
    await ctx.route('**/*',route=>{
      const request=route.request();
      const u = new URL(request.url());
      if (u.origin===origin) return route.continue();
      const service=offlineRequests.get(u.href);
      if (service && request.method()==='GET') blocked[service]=(blocked[service]||0)+1;
      else errors.push('unexpected-external-request');
      return route.abort('blockedbyclient');
    });
    await ctx.routeWebSocket('**/*',ws=>{errors.push('unexpected-websocket');ws.close();});
  }};
}

// This function runs inside Chromium. Keep the deadline active until the body
// has been decoded, including a server that only sent the HTTP headers.
async function buildCommit(timeout) {
  const res=await fetch('/oculum-build.json',{redirect:'error',signal:AbortSignal.timeout(timeout)});
  if (!res.ok) throw new Error('Build marker unavailable');
  return (await res.json()).commit;
}

// CanvasKit can expose the map semantics and grid before the background
// texture is decoded. Inspect the actual frame saved as evidence.
async function posteaPainted(base64) {
  const image = new Image();
  image.src='data:image/png;base64,'+base64;
  await image.decode();
  const canvas=document.createElement('canvas');
  canvas.width=120;
  canvas.height=70;
  const context=canvas.getContext('2d');
  // Interior of the selected Postea board in the 1440 x 900 desktop fixture.
  context.drawImage(image,445,200,600,350,0,0,120,70);
  const pixels=context.getImageData(0,0,120,70).data;
  let copper=0;
  for(let i=0;i<pixels.length;i+=4) {
    if(pixels[i]>=60 && pixels[i]>=1.35*pixels[i+1]) copper++;
  }
  return copper >= 120*70/10;
}

async function capturePostea(page,output) {
  const deadline=Date.now()+30000;
  do {
    const png=await page.screenshot({timeout:15000});
    if(await page.evaluate(posteaPainted,png.toString('base64'))) {
      fs.writeFileSync(output,png,{flag:'wx'});
      return;
    }
    await page.waitForTimeout(500);
  } while(Date.now()<deadline);
  throw new Error('Postea background missing from the painted viewport');
}

async function play(browser, cfg, row) {
  const {name,width,height}=row;
  const ctx=await browser.newContext({viewport:{width,height},deviceScaleFactor:1,
    serviceWorkers:'block',acceptDownloads:false,hasTouch:name!=='desktop',locale:'it-IT'});
  const p=await ctx.newPage();
  row.blocked={};
  const {errors,install}=monitor(ctx,p,cfg.origin,row.blocked);
  const role=(type,label)=>p.getByRole(type,{name:label,exact:typeof label==='string'});
  const button=n=>role('button',n);
  const screenshot=async suffix=>{
    await p.mouse.move(1,1);
    await p.evaluate(()=>new Promise(r=>requestAnimationFrame(()=>requestAnimationFrame(()=>r()))));
    await p.screenshot({path:path.join(cfg.out,name+suffix+'.png'),timeout:120000});
  };
  const check=async (id, action)=>{
    const step={name:id,result:'failed'};
    row.checks.push(step);
    await action();
    step.result='passed';
  };
  const click=async locator=>{
    await locator.waitFor({state:'visible'});
    if (name==='desktop') await locator.click();
    else await locator.tap();
  };
  const scrollView=async(delta=2000)=>{
    // Flutter draws its own scroll view. Scrolling the DOM does not move it.
    await p.mouse.move(Math.round(width/2),Math.round(height*0.63));
    await p.mouse.wheel(0,delta);
    await p.waitForTimeout(380);
  };
  try {
    await install();
    // Software-rendered CanvasKit can pause while loading the VTT on busy
    // build workers. Keep bounded waits for the same actionable controls.
    p.setDefaultTimeout(90000);
    await check('role-picker',async()=>{
      await p.goto(cfg.origin+'/',{waitUntil:'domcontentloaded',timeout:60000});
      const commit=await p.evaluate(buildCommit,30000);
      assert.equal(commit,cfg.sourceCommit);
      assert.equal(await p.locator('script[src*="flutter_bootstrap.js"]').first().evaluate(s=>new URL(s.src).searchParams.get('v')),commit);
      await p.locator('flt-semantics-placeholder').first().evaluate(e=>e.click(),null,{timeout:90000});
      await button('Master').waitFor({timeout:60000});
      await click(button('Player'));
      // The first launch of a stamped bundle opens its log before the
      // tutorial. Check the version actually rendered by compiled Dart.
      const closeLog=button('Chiudi log');
      await closeLog.waitFor({timeout:60000});
      await p.getByText('Versione '+commit.slice(0,8)+' · log completo dalla build b917217',{exact:true}).waitFor();
      await screenshot('-log');
      if (name==='desktop') await p.mouse.click(5,5);
      else await click(closeLog);
      await closeLog.waitFor({state:'hidden'});
      await role('checkbox','1. Cammino').waitFor({timeout:60000});
      await button('Skippa').waitFor();
      await p.waitForTimeout(550);
      await screenshot('');
    });
    await check('tutorial-forward',async()=>{
      await scrollView();
      await click(button('Avanti'));
      await p.getByRole('checkbox',{name:'2. Identità',checked:true}).waitFor();
      await role('textbox','Nome').waitFor({state:'attached'});
    });
    await check('tutorial-back',async()=>{
      await scrollView();
      await click(button('Indietro'));
      await p.getByRole('checkbox',{name:'1. Cammino',checked:true}).waitFor();
    });
    await check('tutorial-exit',async()=>{
      await click(button('Skippa'));
      await button('Skippa').waitFor({state:'hidden'});
      await p.locator('flutter-view').first().waitFor();
      await p.waitForTimeout(550);
      assert.match(await p.locator('body').ariaSnapshot(),/SCHEDA|Scheda|Personaggio|Inventario/);
      await screenshot('-sheet');
    });
    if (name==='desktop') {
      await check('market-no-funds',async()=>{
        await click(button('Inventario'));
        await click(button('Mercato'));
        await button('Baratta oggetti').waitFor();
        const prices=button(/^\d+ O$/);
        await prices.first().waitFor();
        assert(await prices.count()>0);
        for (const price of await prices.all()) assert(await price.isDisabled());
        await screenshot('-market');
        await click(button('Chiudi'));
        await button('Aggiungi oggetto').waitFor();
      });
      await check('fight-training',async()=>{
        await click(button('Player / Master'));
        await click(button('Master'));
        await click(button('Fight Creator · Prepara uno scontro'));
        assert(await button('Prepara scontro').isDisabled());
        await click(role('checkbox',/Allenamento non letale/));
        await click(role('checkbox',/PT Personaggio/));
        await role('checkbox',/^Totale \d+ · 1 partecipante$/).waitFor();
        assert(await button('Prepara allenamento').isEnabled());
        await p.waitForTimeout(380);
        await screenshot('-fight');
        await click(button('Prepara allenamento'));
        await button('Prepara allenamento').waitFor({state:'hidden'});
        await click(role('checkbox','Combattimento'));
        await button('Turno successivo').waitFor();
        await scrollView(570);
        const management=button(/^Gestione dello scontro/).or(p.getByText('Gestione dello scontro',{exact:true}));
        await click(management.first());
        await p.waitForTimeout(380);
        await scrollView(405);
        await button('Pubblica Fight').waitFor();
        await click(button('Inizia fight'));
        await button('Fine combattimento').waitFor();
        await button('Pubblica Fight').waitFor();
        await screenshot('-fight-started');
      });
      await check('vtt-token',async()=>{
        await click(button('Cambia pagina'));
        await click(role('menuitem','Mappa'));
        await click(button('Mappe pronte'));
        await click(button('Discarica solare di Postea'));
        await button('Mappe di battaglia / Discarica solare di Postea').waitFor();
        await button('Incolla token').first().waitFor();
        assert.equal(await button('Incolla token').count(),1);
        await click(button('Metti token'));
        await button('Togli token').waitFor();
        const map=role('img','Discarica solare di Postea');
        await map.waitFor({state:'attached'});
        await screenshot('-vtt');
        // The map itself is below the VTT controls at desktop height.
        const before=await map.boundingBox();
        await scrollView(710);
        await map.waitFor({state:'visible'});
        const board=await map.boundingBox();
        // Flutter clips the semantic element to the initially visible strip
        // of the board. Verify the actual scroll offset and board position.
        assert(before && board && before.y>board.y && board.y>=0 && board.y<height/3 &&
          board.width>width/3, 'The map must scroll into the viewport');
        await p.mouse.move(1,1);
        await capturePostea(p,path.join(cfg.out,name+'-vtt-board.png'));
        await p.mouse.move(380,Math.round(height*0.77));
        await p.mouse.wheel(0,-710);
        await p.waitForTimeout(380);
        await click(button('Togli token'));
        await button('Metti token').waitFor();
      });
    }
    await check('runtime-clean',async()=>{
      assert.deepEqual(p.viewportSize(),{width,height});
      assert.equal(await p.evaluate(()=>document.documentElement.scrollWidth>innerWidth+1),false);
      assert.deepEqual([...new Set(errors)],[]);
    });
  } catch (error) {
    await screenshot('-failed').catch(()=>{});
    // Never print or publish raw page text, network bodies, user IDs or storage.
    const line=error.stack?.match(/qa_oculum_browser\.cjs:(\d+):\d+/)?.[1];
    const reason=[error.name,...new Set(errors)].join(',');
    throw new Error(name+'/'+row.checks.at(-1)?.name+' '+reason+(line?' at runner:'+line:''));
  } finally {await ctx.close();}
}

async function finishReport(browser,report,write) {
  try { if (browser) await browser.close(); }
  catch { report.errors.push('browser shutdown failed'); }
  if (report.errors.length) report.result='failed';
  write(JSON.stringify(report,null,2)+'\n');
}

async function main(args){
  const cfg=options(args);
  const report={schemaVersion:1,sourceCommit:cfg.sourceCommit,result:'failed',viewports:[],errors:[],
    limitations:['Local synthetic profiles. Google Identity, GitHub update checks, Flutter font fallbacks and remote services are blocked.',
      'Viewport checks do not certify physical devices, installed applications or live multiplayer.']};
  let browser;
  try {
    const {chromium}=require('playwright');
    browser=await chromium.launch({headless:true});
    for (const [name,width,height] of [['desktop',1440,900],['tablet',768,1024],['phone',390,844]]){
      const row={name,width,height,screenshot:'browser/'+name+'.png',checks:[]};
      report.viewports.push(row);
      try {await play(browser,cfg,row);}
      catch(error){report.errors.push(error.message);}
      console.log(name,row.checks.map(c=>c.name+'='+c.result).join(' '));
    }
    if (!report.errors.length)report.result='passed';
  }catch(error){report.errors.push('browser setup: '+error.name);}
  finally{
    await finishReport(browser,report,body=>fs.writeFileSync(path.join(cfg.out,'report.json'),body,{flag:'wx'}));
  }
  if(report.result!=='passed')process.exitCode=1;
}
module.exports={options,play,monitor,buildCommit,finishReport};
if(require.main===module)main(process.argv.slice(2)).catch(e=>{console.error(e.message);process.exitCode=1;});
