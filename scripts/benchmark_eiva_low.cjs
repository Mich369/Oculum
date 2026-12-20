// Start the private Eiva benchmark on localhost /prova/ separately.
// Linux: taskset -c 3,4 node scripts/benchmark_eiva_low.cjs /tmp/eiva-first
// Repeat with another empty output path and --reverse. Pick two available CPUs.
// Optional --pc-only or --phone-only repeats one viewport under the same load.
// Requires Playwright and /usr/bin/chromium. No external URL, campaign or server writes.
'use strict';
const fs = require('node:fs');
const path = require('node:path');
const { chromium } = require('playwright');
const app = 'http://127.0.0.1:3000/prova/';
const output = process.argv[2];
if (!output || output.startsWith('--')) throw Error('Provide an output folder.');
fs.mkdirSync(output, {recursive:true, mode:0o700});
const modes = ['flutter','light','balanced','full'];
const devices = [
  {name:'phone', width:390, height:844, x:188, y:550, touch:true},
  {name:'pc', width:1024, height:640, x:858, y:76, touch:false},
];
const cpuRate = 4;
const reversed = process.argv.includes('--reverse');
const selected = devices.filter(({name}) =>
  !process.argv.includes(name === 'pc' ? '--phone-only' : '--pc-only'));
if (!selected.length) throw Error('Choose at most one viewport filter.');
if (fs.readdirSync(output).length) throw Error('Use an empty output folder.');

const titles = ['Leggero · Flutter','Leggero · Flame','Bilanciato · Flame','Completo · Flame'];

function displayedResult(text, mode) {
  const panel = text.join('\n').split('Prova conclusa')[1]?.trim() || '';
  const label = titles[modes.indexOf(mode)];
  const data = panel.match(/([\d,]+) FPS\s+p50\s+([\d,]+) ms\s+p95\s+([\d,]+) ms\s+p99\s+([\d,]+) ms\s+Picco\s+([\d,]+) ms\s+(\d+) intervalli in ([\d,]+) s · (\d+) oltre 50 ms/);
  if (!panel.startsWith(label) || !data) {
    throw Error('Missing or mismatched profile: ' + label + '. Inspect its screenshot.');
  }
  const [fps,p50,p95,p99,peak,count,seconds,above50] =
    data.slice(1).map(value => Number(value.replace(',','.')));
  return {fps,p50,p95,p99,peak,count,seconds,above50};
}

async function run(browser, layout, mode) {
  const {name, width, height, x, y, touch} = layout;
  const id = name + '-' + mode;
  const context = await browser.newContext({
    viewport:{width, height}, hasTouch:touch, deviceScaleFactor:1, serviceWorkers:'block',
  });
  const errors = [];
  let offline = false, rejected = 0;
  try {
    await context.route('**/*', route => {
      const request = route.request();
      if (offline || request.method() !== 'GET' || !request.url().startsWith(app)) {
        rejected++;
        return route.abort();
      }
      return route.continue();
    });
    const page = await context.newPage();
    page.on('pageerror', e => errors.push(e.message));
    page.on('console', msg => {if(msg.type() === 'error') errors.push(msg.text())});
    await page.addInitScript(() => window.addEventListener('flutter-first-frame', () => window.ready = true));
    await page.goto(app);
    await page.waitForFunction(() => window.ready === true);
    await page.waitForTimeout(1600);
    offline = true;
    await context.setOffline(true);
    const tap = (px,py) => touch ? page.touchscreen.tap(px,py) : page.mouse.click(px,py);
    const choice = modes.indexOf(mode);
    if (choice > 0) {
      await tap(x,y);
      await page.waitForTimeout(600);
      await tap(x,y + 48 * choice);
      await page.waitForTimeout(650);
    }
    const session = await context.newCDPSession(page);
    await session.send('Emulation.setCPUThrottlingRate', {rate:cpuRate});
    console.log(new Date().toISOString(), 'Start', id);
    await tap(x,height-34);
    // Warm-up (2.8 s) + measurement (12 s). No screenshots, sampling,
    // accessibility tree or page interactions during the replay.
    await page.waitForTimeout(16800);
    await page.screenshot({path:path.join(output,id+'.png')});
    await session.send('Emulation.setCPUThrottlingRate', {rate:1});
    const semantics = page.locator('flt-semantics-placeholder');
    if (await semantics.count()) {
      await semantics.first().evaluate(node => node.click());
      await page.waitForTimeout(550);
    }
    const text = await page.locator('flt-semantics').allTextContents();
    const sample = displayedResult(text,mode);
    const result = {
      name, width, height, mode, cpuRate, chromium:browser.version(),
      rejected, errors, ...sample,
    };
    fs.writeFileSync(path.join(output,id+'.json'), JSON.stringify(result,null,2));
    if (rejected || errors.length) throw Error('Offline or rendering error for ' + id);
    console.log(new Date().toISOString(), 'Done', id, JSON.stringify(sample));
    return result;
  } finally {await context.close();}
}

(async () => {
  const browser = await chromium.launch({
    executablePath:process.env.CHROMIUM || '/usr/bin/chromium',
    args:['--enable-unsafe-swiftshader','--use-gl=angle','--use-angle=swiftshader',
      '--disable-background-networking','--disable-sync','--no-first-run',
      '--host-resolver-rules=MAP * ~NOTFOUND, EXCLUDE 127.0.0.1'],
  });
  try {
    console.log('Chromium', browser.version());
    const results = [];
    for (const layout of reversed ? selected.reverse() : selected) {
      for (const mode of reversed ? modes.slice().reverse() : modes) {
        results.push(await run(browser,layout,mode));
        fs.writeFileSync(path.join(output,'summary.json'), JSON.stringify(results,null,2));
      }
    }
  } finally {await browser.close();}
})().catch(err => {console.error(err); process.exitCode = 1;});
