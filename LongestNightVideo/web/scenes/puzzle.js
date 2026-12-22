import {T,NOISE,rnd,ss,clamp,lerp,eo,eio,ein,expo,BEAT,BAR,W,H,R} from '../engine.js';
import {std,phys,mesh,box,envs,draw,loadEnv,canvasTex} from './common.js';
let S;const NX=8,NY=5,PW=1.2;
export async function initPuzzle(img){await loadEnv('studio','monochrome_studio_02_2k.hdr');const s=new T.Scene();s.background=new T.Color(.72,.66,.58);
 const wood=canvasTex(1024,1024,(x,w,h)=>{x.fillStyle='#e9e0d3';x.fillRect(0,0,w,h);for(let i=0;i<5200;i++){x.fillStyle=`rgba(${rnd(i)>.5?'255,250,240':'160,140,118'},${rnd(i+4)*.09})`;x.fillRect(rnd(i*3)*w,rnd(i*5)*h,30+rnd(i*9)*200,1)}});wood.repeat.set(4,4);
 const tb=mesh(new T.PlaneGeometry(80,80).rotateX(-Math.PI/2),std({map:wood,roughness:.62,envMap:envs.studio,envMapIntensity:.35}),[0,0,0],s);tb.castShadow=false;
 const he=(i,j)=>rnd(i*13+j*71)>.5?1:-1,ve=(i,j)=>rnd(i*17+j*37+5)>.5?1:-1;
 const edge=(p,ax,ay,bx,by,sg)=>{if(!sg){p.lineTo(bx,by);return}const dx=bx-ax,dy=by-ay,nx=-dy*sg,ny=dx*sg;const P=(u,v)=>[ax+dx*u+nx*v,ay+dy*u+ny*v];const bz=(a,b,c)=>p.bezierCurveTo(...P(...a),...P(...b),...P(...c));bz([.2,0],[.44,.02],[.41,-.06]);p; // neck in
  bz([.40,-.10],[.33,-.12],[.33,-.18]);bz([.33,-.29],[.67,-.29],[.67,-.18]);bz([.67,-.12],[.60,-.10],[.59,-.06]);bz([.56,.02],[.8,0],[1,0])};
 const mt=std({map:img,roughness:.5,metalness:0,envMap:envs.studio,envMapIntensity:.28}),sd=std({color:0xcdbda6,roughness:.8,envMap:envs.studio,envMapIntensity:.5});const ps=[];
 for(let i=0;i<NX;i++)for(let j=0;j<NY;j++){const x=i*PW,y=j*PW,p=new T.Shape();p.moveTo(x,y);edge(p,x,y,x+PW,y,j?he(i,j):0);edge(p,x+PW,y,x+PW,y+PW,i<NX-1?ve(i+1,j):0);edge(p,x+PW,y+PW,x,y+PW,j<NY-1?-he(i,j+1):0);edge(p,x,y+PW,x,y,i?-ve(i,j):0);
  const g=new T.ExtrudeGeometry(p,{depth:.13,bevelEnabled:true,bevelSize:.012,bevelThickness:.02,bevelSegments:3,curveSegments:10,bevelOffset:-.016});const uv=g.attributes.uv,ps3=g.attributes.position;for(let k=0;k<uv.count;k++)uv.setXY(k,ps3.getX(k)/(NX*PW),ps3.getY(k)/(NY*PW));g.translate(-x-PW/2,-y-PW/2,0);g.rotateX(-Math.PI/2);const m=new T.Mesh(g,[mt,sd]);m.castShadow=m.receiveShadow=true;const home=new T.Vector3(x+PW/2-NX*PW/2,.02,-(y+PW/2-NY*PW/2));m.userData={home,i,j};s.add(m);ps.push(m)}
 // order: scattered, last one = (5,2)
 const last=ps.find(p=>p.userData.i==5&&p.userData.j==2);const ord=ps.filter(p=>p!=last).sort((a,b)=>{const f=p=>Math.hypot(p.userData.i-2.2,p.userData.j-1.6)+rnd(p.userData.i*7+p.userData.j)*1.6;return f(a)-f(b)});ord.push(last);
 const l=new T.DirectionalLight(0xfff0dc,3.0);l.position.set(-7,11,-6);l.castShadow=true;Object.assign(l.shadow.camera,{left:-11,right:11,top:11,bottom:-11,near:1,far:40});l.shadow.mapSize.set(3072,3072);l.shadow.bias=-.0004;l.shadow.normalBias=.01;l.shadow.radius=3;s.add(l);
 S={s,ord,last,cam:new T.PerspectiveCamera(34,W/H,.1,200)}}
export const lastPos=()=>{const p=S.last.position.clone().project(S.cam);return[(p.x*.5+.5)*W,(-p.y*.5+.5)*H]};
// pieces land in waves on half beats 0..5.5, last dragged by cursor lands at beat 6
export function puzzleShot(tg,j,t,ts,v=0){let b=t/BEAT;if(v)b=20;const n=S.ord.length;S.ord.forEach((m,k)=>{const h=m.userData.home;const isL=k==n-1;const land=isL?6:.0+Math.pow(k/(n-2),.9)*5.0;const lq=isL?6:Math.floor(land*2)/2+.5+rnd(k*3)*.0;const dur=isL?2.6:1.5;const u=clamp((b-(lq-dur))/dur);const e=isL?eio(u):1-Math.pow(1-u,3);const a=rnd(k*5.1)*6.28,r=isL?0:5+rnd(k*9.1)*5;const sx=isL?h.x+3.4:h.x*1.4+Math.abs(Math.cos(a))*r-1.5,sz=isL?h.z+3.6:h.z*1.5+Math.sin(a)*r;const q=1-e;const drop=isL?Math.sin(Math.PI*clamp(u,0,1))*.0+ (1-ss(.88,1,u))*.55:q*7*(.5+rnd(k*2.2));
  m.position.set(lerp(sx,h.x,isL?ss(0,.86,u):e),h.y+drop,lerp(sz,h.z,isL?ss(0,.86,u):e));m.rotation.set(q*(rnd(k)-.5)*(isL?0:3),q*(rnd(k*3)-.5)*(isL?.5:5),q*(rnd(k*7)-.5)*(isL?0:3));m.visible=isL||u>0});
 const c=S.cam;if(v==0){const k=t/(2*BAR);const a=lerp(-.24,-.03,k);const r=lerp(20.6,18.9,k);c.fov=36;const el=lerp(.86,1.06,k);c.position.set(Math.sin(a)*r*Math.cos(el),r*Math.sin(el),Math.cos(a)*r*Math.cos(el));c.up.set(0,1,0);c.lookAt(lerp(-4.3,-4.45,k),0,.75)}else{c.fov=30;c.up.set(0,0,-1);c.position.set(0,11-t*1.5,0);c.lookAt(0,0,0)}
 draw(S.s,c,tg,j)}
