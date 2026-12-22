import {T,W,H,bar,beat,BAR,BEAT,DROP,line,io,font,ss,eo,eio,ein,expo,lerp,clamp,tex,rnd} from './engine.js';
import {initEarth,earth,ll,sunAt} from './scenes/earth.js';
import {initLaunch,engineShot,launchShot,catchShot,shipShot,heroShot} from './scenes/launch.js';
import {initChip,chipShot} from './scenes/chip.js';
import {initPuzzle,puzzleShot,lastPos} from './scenes/puzzle.js';
import {initVault,vaultShot,vaultFrac} from './scenes/vault.js';
import {initTruck,truckShot} from './scenes/truck.js';
import {initOrbit,orbitShot,initSolar,solarShot,solarPts} from './scenes/orbit.js';
const need=(new URLSearchParams(location.search)).get('only')?.split(',').filter(x=>x);const N=k=>!need?.length||need.includes(k);
export async function init(){await initEarth();if(N('launch')||N('cover'))await initLaunch();if(N('chip'))initChip();if(N('puzzle'))await initPuzzle(await tex('puzzle.jpg'));if(N('vault'))initVault();if(N('truck'))initTruck();if(N('orbit'))initOrbit();if(N('solar'))await initSolar(tex)}
const AM='#FFB65C',WH='#fff',INK='#2a2018';
const B=n=>n*BEAT;
// slerp on sphere
const sl=(a,b,k)=>{const A=ll(...a),C=ll(...b),w=A.angleTo(C);return A.multiplyScalar(Math.sin((1-k)*w)/Math.sin(w)).add(C.multiplyScalar(Math.sin(k*w)/Math.sin(w)))};
const clock=(X,s,p,x=120,y=128,col=WH)=>{if(p<=0)return;const e=expo(p);X.save();X.globalAlpha=e;X.fillStyle=AM;X.shadowColor='rgba(0,0,0,.45)';X.shadowBlur=14;X.beginPath();X.arc(x+9,y-15,8,0,7);X.fill();X.restore();line(X,s,x+36,y,{size:44,w:700,l:'en',in:1,a:e,col});const w=(X.save(),X.font=font(700,44,'en'),X.measureText(s).width);X.restore();line(X,'北京时间',x+36+w+18,y-2,{size:30,w:500,in:1,a:e*.8,col})};
// fact block bottom-left
function fact(X,t,{tag,title,num,cap,cap2,col=WH,acc=AM,ns=232,y=H-120,x=120,t0=0,tn=B(2),tc=B(3),tc2=B(4),sh=.55}){const p=(a,d=.75)=>clamp((t-a)/d);
 let yy=y;const o={col,shadow:sh};if(cap2){line(X,cap2,x,yy,{...o,size:46,w:500,in:p(tc2)});yy-=68}if(cap){line(X,cap,x,yy,{...o,size:cap2?46:50,w:cap2?500:500,in:p(tc)});yy-=74}if(num){line(X,num,x-8,yy,{...o,size:ns,w:800,l:'en',in:p(tn,.6),st:.2});yy-=ns*.80+34}
 if(title){line(X,title,x,yy,{...o,size:80,w:900,in:p(t0)})}if(tag)line(X,tag,x+2,yy-104,{...o,col:acc,size:34,w:700,l:'en',in:p(t0),sp:3})}
const mid=(X,s,y,t,a,b,o={})=>{const q=io(t,a,b,o.di||.9,o.dout||.35);line(X,s,W/2+(o.dx||0),y,{al:'center',size:92,w:900,...o,...q})};
const S=[];const add=(name,a,b,o)=>S.push({name,a:bar(a),b:bar(b),...o});
// 1 ─ China at night -> Pacific -> Texas
const UT=20.84;
add('night',-5.02,-1,{N:t=>t<BAR*1.6?3:8,raw:1,render(t,tg,j){const u=t/(4.02*BAR);const k=ein(clamp((u-.36)/.64))*.96+u*.04;const p=sl([lerp(19,13,1-Math.pow(1-clamp(u/.5),2.6)),lerp(110,113,clamp(u/.5))],[22,-101],k);const pb=1-Math.pow(1-clamp(u/.5),2.6);const alt=lerp(1.40,1.13,ss(.55,1,u))-.27*(1-pb)+.22*Math.sin(Math.PI*clamp((u-.4)/.6));const pos=p.clone().multiplyScalar(alt);const ah=sl([39,119],[27,-97.5],clamp(k*1.02));const nxt=sl([13,113],[22,-101],Math.min(1,k+.02)).sub(p).normalize();const north=ll(80,-170);const up=ll(42,120).lerp(north,ss(.3,.8,u)).normalize();const tgt=ah.multiplyScalar(lerp(1.03,1,u));earth(tg,j,{pos,tgt,up,fov:lerp(42,50,u),sun:sunAt(lerp(20.83,21.2,k)),lightI:2.8,night:1.25,starI:.9})},
 post(t,P){P.expo.value=1.05;P.fade.value=0},
 text(t,X){const e1=BAR*2;
  mid(X,'冬至夜 你睡着的时候',250,t+.55,0,BAR+.55,{size:104});
  mid(X,'北半球 正在经历',196,t,BAR,e1,{size:56,w:700});mid(X,'一年中最长的一夜',318,t,BAR+.12,e1,{size:112});
  mid(X,'而人类 一夜没睡',H/2+36,t,e1+.05,e1+BAR*.98,{size:112});
  const q=t-e1-BAR;if(q>0){mid(X,'最长的一夜',H/2+40,q,0,BAR*1.2,{size:188,di:.8});mid(X,'2026.12.22  冬至',H/2+140,q,.25,BAR*1.2,{size:44,w:600,l:'en',sp:6,col:AM});}}});
// 2 ─ silence, engines
add('engine',-1,1,{N:4,render(t,tg,j,ts){engineShot(tg,j,t-BAR,ts)},post(t,P){const b=(t-BAR)/BEAT;P.expo.value=b<0?1.5:1;P.flash.value=b>3.25?Math.pow((b-3.25)/.75,2)*3.2:0;P.flashC.value.setRGB(1,.86,.66);P.bloom.value=b<0?.05:.13},
 text(t,X){const b=t/BEAT;if(b<4){clock(X,'05:14',clamp(t/.5));for(let i=1;i<4;i++){const q=b-i;if(q>=0&&q<1){X.save();X.globalAlpha=clamp(q*8)*(1-ss(.7,1,q));X.restore();line(X,String(4-i),W/2,H/2+88,{size:250,w:800,l:'en',al:'center',in:1,a:Math.min(1,q*10)*(1-ss(.6,1,q)),shadow:.8})}}}
  else{const u=t-BAR;const c=u<BEAT?3:u<2*BEAT?13:33;}}});
add('launch',1,1.625,{N:3,render(t,tg,j,ts){launchShot(tg,j,t,ts,0)},post(t,P){P.flash.value=2.2*Math.exp(-t*9);P.flashC.value.setRGB(1,.86,.66);P.scrim.value=.6;P.vig.value=.35;P.con.value=.35},text(t,X){fact(X,t+.1,{tag:'SPACEX',title:'星舰 第16次飞行',cap:'33 台发动机 同时点火',t0:0,tc:B(1),y:H-110})}});
add('launch2',1.625,2,{N:6,render(t,tg,j,ts){launchShot(tg,j,t+2.05,ts,1)},post(t,P){P.scrim.value=.6;P.vig.value=.35;P.con.value=.35},text(t,X){fact(X,9,{tag:'SPACEX',title:'星舰 第16次飞行',cap:'33 台发动机 同时点火',y:H-110})}});
// 3 ─ Opus 5.6
add('puzzle',2,4,{N:t=>t<B(5)?7:3,render(t,tg,j,ts){puzzleShot(tg,j,t,ts,0)},post(t,P){P.vig.value=.35;P.grain.value=.025;P.bloom.value=.05},
 text(t,X){const b=t/BEAT;if(b>3.35&&b<7.6){const[x,y]=lastPos();const cx=x+10,cy=y+6;const s=2.3*(b>5.95&&b<6.15?.86:1);X.save();X.globalAlpha=ss(3.35,3.6,b)*(1-ss(7.2,7.6,b));X.translate(cx,cy);X.scale(s,s);X.shadowColor='rgba(0,0,0,.4)';X.shadowBlur=10;X.shadowOffsetY=5;X.beginPath();[[0,0],[0,25],[5.8,19.6],[9.6,28.4],[13.6,26.7],[9.8,18],[17.6,17.4]].forEach((p,i)=>i?X.lineTo(...p):X.moveTo(...p));X.closePath();X.fillStyle='#fff';X.fill();X.shadowColor='transparent';X.lineWidth=1.5;X.strokeStyle='#111';X.stroke();X.restore()}
  const c=Math.min(5,Math.max(0,Math.floor(b-1)));fact(X,t,{tag:'ANTHROPIC',title:'Claude Opus 5.6',num:(b<6?Math.min(4,c):5)+'/5',cap:'自己用鼠标拼拼图',cap2:'上一代 一次都没拼完',col:INK,acc:'#B4552D',sh:0,tn:B(1),tc:B(2),tc2:B(6),ns:210})}});
// 4 ─ GPT-Ada
add('chip',4,6,{N:t=>t<B(6)?10:5,shutter:.55,render(t,tg,j,ts){chipShot(tg,j,t,ts,0)},post(t,P){P.scrim.value=.66;P.expo.value=1.5;P.bloom.value=.11;P.flash.value=.6*Math.exp(-t*10)},text(t,X){fact(X,t,{tag:'OPENAI',title:'GPT-Ada 自己设计芯片',num:'5.0×',cap:'平均吞吐量是参考核心的 5 倍',cap2:'目前仅限受邀使用',tn:B(4),tc:B(4.5),tc2:B(5.5)})}});
// 5 ─ catch
add('catchA',6,6.5,{N:3,render(t,tg,j,ts){catchShot(tg,j,t,ts,1)},post(t,P){P.scrim.value=.55;P.vig.value=.4;P.con.value=.35},text(t,X){clock(X,'05:21',clamp(t/.5));fact(X,t,{title:'起飞 6分29秒 后',y:H-110})}});
add('catchB',6.5,8,{N:3,render(t,tg,j,ts){catchShot(tg,j,t+B(2),ts,0)},post(t,P){P.scrim.value=.55;P.vig.value=.4;P.con.value=.35},text(t,X){clock(X,'05:21',1);const u=t+B(2);if(u<B(4))fact(X,9,{title:'起飞 6分29秒 后',y:H-110});else fact(X,u-B(4),{title:'塔臂 接住了它',cap:'近两年来第一次接住助推器',tc:B(1),y:H-110})}});
// 6 ─ Cyber
add('vault',8,10,{N:3,render(t,tg,j,ts){vaultShot(tg,j,t,ts,0)},post(t,P){P.scrim.value=.93;P.expo.value=1.4;P.bloom.value=.10;P.flash.value=.35*Math.exp(-t*10)},text(t,X){const b=t/BEAT;fact(X,t,{tag:'OPENAI',title:'GPT-6.2 Cyber',num:Math.round(vaultFrac(b)*100)+'%',cap:'远程漏洞利用测试',cap2:'只开放给通过审核的防御者',tn:0,tc:B(2),tc2:B(5)})}});
// 7 ─ Slate
add('truck',10,12,{N:t=>t<B(4)?3:7,render(t,tg,j,ts){truckShot(tg,j,t,ts,0)},post(t,P){P.scrim.value=.88;P.expo.value=1.3;P.flash.value=.35*Math.exp(-t*10)},text(t,X){fact(X,t,{tag:'SLATE',title:'平价电动皮卡 开始量产',num:'$24,950',cap:'工厂里有 374 台机器人',tn:B(2),tc:B(3),ns:200})}});
// 8 ─ montage, one shot per beat
const M=[['33','台发动机 点火',(tg,j,t,ts)=>engineShot(tg,j,B(2.35)+t*.6,ts),1],['5/5','拼图 全部拼完',(tg,j,t,ts)=>puzzleShot(tg,j,t,ts,1),1.0],['5.0×','AI 设计的芯片',(tg,j,t,ts)=>chipShot(tg,j,t,ts,1),1.5],['100%','漏洞测试 满分',(tg,j,t,ts)=>vaultShot(tg,j,t,ts,1),1.3],['374','台机器人 造车',(tg,j,t,ts)=>truckShot(tg,j,t+B(1.5),ts,1),1.25],['24','颗卫星 入轨',(tg,j,t,ts)=>orbitShot(tg,j,t+3,ts,0),1.15]];
M.forEach(([n,c,r,e],i)=>add('m'+i,12+i/4,12+(i+1)/4,{N:2,render(t,tg,j,ts){r(tg,j,t,ts)},post(t,P){P.expo.value=e;P.dim.value=.42;P.flash.value=.5*Math.exp(-t*26)},text(t,X){const s=1+.10*Math.exp(-t*9)+t*.03;X.save();X.translate(W/2,H/2);X.scale(s,s);X.translate(-W/2,-H/2);line(X,n,W/2,H/2+100,{size:400,w:800,l:'en',al:'center',in:1});line(X,c,W/2,H/2+230,{size:72,w:900,al:'center',in:1});X.restore()}}));
add('same',13.5,14,{N:1,raw:1,render(t,tg,j){earth(tg,j,{pos:ll(13,113).multiplyScalar(1.4),tgt:ll(39,119),up:ll(42,120),fov:42,sun:sunAt(20.83),lightI:.0,night:0,starI:0,sunI:0})},post(t,P){P.dim.value=1;P.grain.value=.02},text(t,X){line(X,'都在同一个晚上',W/2,H/2+44,{size:128,w:900,al:'center',in:clamp((t+.12)/.5)})}});
// 9 ─ orbit
add('orbit',14,16,{N:3,render(t,tg,j,ts){orbitShot(tg,j,t,ts,0)},post(t,P){P.expo.value=1.15},text(t,X){clock(X,'06:30',clamp(t/.5));fact(X,t,{title:'天亮前一小时',cap:'24 颗卫星 全部入轨',tc:B(2),y:H-110})}});
// 10 ─ solstice
add('solar',16,18,{N:3,render(t,tg,j,ts){solarShot(tg,j,t,ts)},post(t,P){P.expo.value=1.0;P.bloom.value=.12},text(t,X){const P=solarPts();const L=['冬至','春分','夏至','秋分'];const f=ss(0,.5,t)*(1-ss(B(3.2),B(4.4),t));P.forEach(([x,y],i)=>{line(X,L[i],x+(i==2?-30:i==0?62:26),y+(i==1?-26:52),{size:i?32:46,w:i?500:900,in:1,a:f*(i?.65:1),col:i?WH:AM,al:i==2?'right':'left'})});
 mid(X,'这一刻 地球走到转折点',190,t,.1,B(4.1),{size:84});mid(X,'从这里开始 光一天天回来',190,t,B(4.3),2*BAR+.4,{size:84})}});
// 11 ─ sunrise / the ship comes home / good morning
const dawn=(tg,j,u,h0,h1,d0,d1)=>{const n=ll(lerp(30,31.5,u),lerp(108,112,u));const pos=n.clone().multiplyScalar(1.062);const sun=sunAt(lerp(h0,h1,u));const hz=sun.clone().sub(n.clone().multiplyScalar(sun.dot(n))).normalize();const d=lerp(d0,d1,u)*Math.PI/180;const dir=hz.multiplyScalar(Math.cos(d)).add(n.clone().multiplyScalar(-Math.sin(d)));earth(tg,j,{pos,tgt:pos.clone().add(dir),up:n,fov:44,sun,lightI:2.8,night:1.1,starI:.8,sunI:1})};
add('sunrise',18,20,{N:3,raw:1,render(t,tg,j){dawn(tg,j,t/(2*BAR),21.985,22.36,17,15.6)},post(t,P){P.bloom.value=.15},
 text(t,X){mid(X,'天亮了',300,t,B(1),B(3.8),{size:170,di:.9});mid(X,'从今天起',212,t,B(3.9),B(8.2),{size:60,w:700});mid(X,'每个白天 都比昨天更长',326,t,B(4.1),B(8.2),{size:100})}});
add('ship',20,21.25,{N:3,render(t,tg,j,ts){shipShot(tg,j,t,ts)},post(t,P){P.scrim.value=.55;P.vig.value=.4;P.con.value=.35;P.flash.value=.5*Math.exp(-t*7);P.flashC.value.setRGB(1,.86,.66)},
 text(t,X){clock(X,'12.23  03:45',clamp(t/.5));fact(X,t,{title:'22 个半小时后',cap:'飞船也回来了',tc:B(1.4),y:H-110})}});
add('hero',21.25,22.25,{N:4,render(t,tg,j,ts){heroShot(tg,j,t,ts)},post(t,P){P.vig.value=.6;P.con.value=.3;P.bloom.value=.2;P.expo.value=.95;P.scrim.value=.3},
 text(t,X){fact(X,t,{title:'人类历史上第一次',cap:'整枚火箭 完整回到发射台',tc:B(1),y:H-110})}});
add('morning',22.25,23.87,{N:3,raw:1,render(t,tg,j){dawn(tg,j,t/(1.62*BAR),22.38,22.78,15.8,14)},post(t,P){const L=1.62*BAR;P.bloom.value=.16;P.fade.value=ss(L-1.25,L-.1,t);P.flash.value=.25*Math.exp(-t*6)},
 text(t,X){mid(X,'早安 人类',310,t,.12,1.62*BAR,{size:160,di:1.0,dout:.9})}});
export const scenes=S;

if(need?.includes('cover'))S.splice(0,S.length,{name:'cover',a:0,b:3,N:8,render(t,tg,j,ts){heroShot(tg,[j[0]-300,j[1]],B(3.6),3)},post(t,P){P.vig.value=.6;P.con.value=.35;P.bloom.value=.2;P.expo.value=.88;P.scrim.value=.35;P.grain.value=.015},
 text(t,X){const o={in:1,shadow:.6};line(X,'最长的',110,430,{...o,size:236,w:900});line(X,'一夜',110,700,{...o,size:236,w:900});line(X,'2026 冬至夜 人类做了这些事',118,830,{...o,size:60,w:700,col:'#FFE2B4'});line(X,'星舰 · Opus 5.6 · GPT-Ada · 2.5万美元皮卡',118,918,{...o,size:42,w:500})}});
if(need?.length&&need.includes('pic'))S.splice(0,S.length,{name:'pic',a:0,b:1,N:6,raw:1,render(t,tg,j){const pos=ll(24,128).multiplyScalar(3.5),tgt=ll(0,0).multiplyScalar(0),up=ll(85,100);earth(tg,j,{pos,tgt,up,fov:38,sun:sunAt(.2,-12),lightI:3.4,starI:1.6})},post(t,P){P.vig.value=0;P.grain.value=0;P.expo.value=1.25;P.bloom.value=.05}});
