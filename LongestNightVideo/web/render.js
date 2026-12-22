// node render.js still f1,f2 out/ | node render.js range a b out.mp4 [port]
const {chromium}=require('playwright'),http=require('http'),fs=require('fs'),p=require('path'),{spawn}=require('child_process');const R=__dirname;
const mt={js:'text/javascript',html:'text/html',woff2:'font/woff2',jpg:'image/jpeg',png:'image/png'};
const s=http.createServer((q,s)=>{let u=decodeURIComponent(q.url.split('?')[0]);if(u=='/')u='/index.html';let f=u.startsWith('/three/')?p.join(R,'../npm/node_modules',u):p.join(R,u);s.setHeader('content-type',mt[f.split('.').pop()]||'application/octet-stream');fs.createReadStream(f).on('error',()=>{s.statusCode=404;s.end()}).pipe(s)});
(async()=>{const[,,mode,...a]=process.argv;await new Promise(r=>s.listen(0,r));const b=await chromium.launch({args:['--use-angle=swiftshader','--enable-unsafe-swiftshader','--ignore-gpu-blocklist']});const g=await b.newPage();
g.on('console',m=>{const x=m.text();if(!/GPU stall|Automatic fallback/.test(x))console.log(x.slice(0,1500))});g.on('pageerror',e=>{console.log('ERR',e.stack||e);process.exit(1)});
await g.goto('http://localhost:'+s.address().port+'/'+'?only='+(process.env.ONLY||'')+'&s='+(process.env.S||1)+'&n='+(process.env.NS||0));await g.waitForFunction('window.ok',null,{timeout:90000});
const fr=async(f,o)=>{const[d,ms]=await g.evaluate(([f,o])=>frame(f,o),[f,o]);return[Buffer.from(d,'base64'),ms]};
if(mode=='still'){fs.mkdirSync(a[1],{recursive:true});const N=a[2]?{N:+a[2]}:{};for(const f of a[0].split(',')){const[d,ms]=await fr(Math.round(+f*30),N);fs.writeFileSync(p.join(a[1],`t${(+f).toFixed(2).padStart(5,'0')}.jpg`),d);console.log('t',f,Math.round(ms)+'ms')}}
else if(mode=='list')console.log(JSON.stringify(await g.evaluate('sceneList')));
else{const[x,y,o]=a;const tmp=o.replace('.mp4','.part.mp4');const ff=spawn('ffmpeg',['-v','error','-y','-f','image2pipe','-c:v','mjpeg','-r','30','-i','-','-c:v','libx264','-preset','medium','-crf','14','-pix_fmt','yuv420p','-vf','scale=in_range=pc:out_color_matrix=bt709:out_range=tv','-colorspace','bt709','-color_primaries','bt709','-color_trc','bt709','-r','30','-threads','2',tmp],{stdio:['pipe','inherit','inherit']});const t0=Date.now();
for(let f=+x;f<+y;f++){const[d]=await fr(f);if(!ff.stdin.write(d))await new Promise(r=>ff.stdin.once('drain',r));if((f-x)%30==0)console.log(f,((Date.now()-t0)/1000/(f-x+1)).toFixed(2)+'s/f')}
ff.stdin.end();await new Promise(r=>ff.on('close',r));fs.renameSync(tmp,o);console.log('done',o)}
await b.close();process.exit(0)})()
