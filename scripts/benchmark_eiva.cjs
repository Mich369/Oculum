// Isolated web rehearsal. The legacy widget has no projectile effect.
const {chromium} = require("playwright");
const root=process.argv[2]||"http://127.0.0.1:18768/";
if(new URL(root).hostname!=="127.0.0.1") throw Error("Local server only");
const percentile=(xs,p)=>xs.slice().sort((a,b)=>a-b)[Math.ceil(p*xs.length)-1];
const avg=a=>a.reduce((x,y)=>x+y,0)/a.length;
const round=n=>+n.toFixed(2);
(async()=>{
 const b=await chromium.launch({executablePath:process.env.CHROMIUM || '/usr/bin/chromium', args:['--enable-unsafe-swiftshader','--no-sandbox','--autoplay-policy=no-user-gesture-required']});
 try{
 for(const mode of ['original','flutter','light','balanced','full']){
 const page=await b.newPage({viewport:{width:960,height:540}});
 const samples=[], errors=[],sounds=[];
 await page.route('**/*',r=>new URL(r.request().url()).hostname==='127.0.0.1'?r.continue():r.abort());
 page.on('pageerror',e=>errors.push(e.message));
 page.on('request',r=>{if(r.url().endsWith('.mp3'))sounds.push(r.url().split('/').pop())});
 await page.addInitScript(()=>{window.first=null;window.addEventListener('flutter-first-frame',()=>window.first=performance.now())});
 await page.goto(root+'?mode='+mode);
 await page.waitForFunction(()=>window.first!==null);
 await page.waitForTimeout(1400);
 const client=await page.context().newCDPSession(page);
 await client.send('Performance.enable');
 const metrics=async()=>Object.fromEntries((await client.send('Performance.getMetrics')).metrics.map(m=>[m.name,m.value]));
 const start=await metrics();
 const sampler=setInterval(async()=>{try{const m=await metrics();samples.push(m.JSHeapUsedSize/1048576)}catch{}},400);
 await page.evaluate(()=>{window.intervals=[];let last=performance.now();function step(t){if(t>last)intervals.push(t-last);last=t;window.ani=requestAnimationFrame(step)};step(last)});
 await page.mouse.click(395,516);
 await page.waitForTimeout(8100);
 const data=await page.evaluate(()=>{cancelAnimationFrame(ani);return {first,intervals}});
 clearInterval(sampler);
 const end=await metrics();
 const arr=data.intervals.slice(1);
 const result={mode,firstMs:round(data.first),n:arr.length,browserFPS:round(1000/avg(arr)),p50:round(percentile(arr,.5)),p95:round(percentile(arr,.95)),p99:round(percentile(arr,.99)),peak:round(Math.max(...arr)),above50:arr.filter(x=>x>50).length,heapMiB:round(avg(samples)),peakHeapMiB:round(Math.max(...samples)),mainThreadBusyPct:round((end.TaskDuration-start.TaskDuration)*100/(end.Timestamp-start.Timestamp)),errors,sounds};
 console.log(JSON.stringify(result));
 if(process.env.OCULUM_BENCH_DIR)await page.screenshot({path:process.env.OCULUM_BENCH_DIR+'/'+mode+'.png'});
 await page.close();
 }
 }finally{await b.close()}
})().catch(err=>{console.error(err);process.exitCode=1});
