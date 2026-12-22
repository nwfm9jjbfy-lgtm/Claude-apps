import {T,NOISE,rnd,ss,clamp,lerp} from '../engine.js';
import {std,mesh,box,canvasTex,beams,envs} from './common.js';
const PI=Math.PI;
let steelB,tileT;
function steelTex(){return canvasTex(1024,2048,(x,w,h)=>{x.fillStyle='#b9babd';x.fillRect(0,0,w,h);
 for(let i=0;i<40;i++){const y=i*h/40;for(let k=0;k<16;k++){const v=168+rnd(i*31+k)*34;x.fillStyle=`rgb(${v},${v},${v+3})`;x.fillRect(k*w/16+(i%2)*w/32,y,w/16,h/40)}x.fillStyle='rgba(70,70,75,.55)';x.fillRect(0,y,w,2.5)}
 for(let i=0;i<2600;i++){x.fillStyle=`rgba(${rnd(i)>.5?'255,255,255':'60,60,66'},${rnd(i+9)*.07})`;x.fillRect(rnd(i*3)*w,rnd(i*5)*h,2+rnd(i*7)*3,20+rnd(i*11)*160)}})}
function tiles(){return canvasTex(1024,1024,(x,w,h)=>{x.fillStyle='#050506';x.fillRect(0,0,w,h);const s=22;for(let r=0;r<h/s+2;r++)for(let c=0;c<w/(s*1.1547)+2;c++){const cx=(c+(r%2)*.5)*s*1.1547,cy=r*s;const v=16+rnd(r*97+c)*16;x.fillStyle=`rgb(${v},${v},${v+1})`;x.beginPath();for(let k=0;k<6;k++){const a=PI/3*k+PI/6;x.lineTo(cx+Math.cos(a)*s*.62,cy+Math.sin(a)*s*.62)}x.fill()}})}
export function mats(){if(steelB)return;steelB=steelTex();tileT=tiles();tileT.repeat.set(5,9)}
export function enginePos(){const o=[];for(let i=0;i<3;i++)o.push([.98*Math.cos(i*2*PI/3+.3),.98*Math.sin(i*2*PI/3+.3),0]);for(let i=0;i<10;i++)o.push([2.45*Math.cos(i*PI/5),2.45*Math.sin(i*PI/5),1]);for(let i=0;i<20;i++)o.push([3.98*Math.cos(i*PI/10+.08),3.98*Math.sin(i*PI/10+.08),2]);return o}
const bell=()=>new T.LatheGeometry([[.16,1.9],[.17,1.6],[.27,1.35],[.42,.95],[.53,.5],[.6,0],[.57,0],[.5,.5],[.39,.95],[.24,1.35],[.12,1.6]].map(p=>new T.Vector2(...p)),40);
export function booster(env){mats();const g=new T.Group();const st=std({map:steelB,metalness:.82,roughness:.36,envMap:env,envMapIntensity:1.5});const dk=std({color:0x17181b,metalness:.7,roughness:.5,envMap:env});
 const b=mesh(new T.CylinderGeometry(4.5,4.5,69,96,1,true),st,[0,36.5,0],g);
 mesh(new T.CylinderGeometry(4.52,4.6,3,96,1,true),dk,[0,1.8,0],g);mesh(new T.CircleGeometry(4.5,64).rotateX(PI/2),std({color:0x222327,metalness:.8,roughness:.55,envMap:env}),[0,1.4,0],g);
 for(const s of[1,-1]){const c=box(1.1,24,1.7,st,[s*4.75,15,0],g);box(1.0,5,1.4,st,[s*4.8,44,0],g)}
 box(.7,56,.9,dk,[0,36,4.62],g);
 // hot stage truss
 const hl=[];for(let i=0;i<18;i++){const a=i/18*2*PI,c=(i+1)/18*2*PI;hl.push([[4.4*Math.cos(a),70.6,4.4*Math.sin(a)],[4.4*Math.cos(c),73,4.4*Math.sin(c)],.22]);hl.push([[4.4*Math.cos(c),70.6,4.4*Math.sin(c)],[4.4*Math.cos(a),73,4.4*Math.sin(a)],.22])}g.add(beams(hl,dk));
 // grid fins x3
 const fins=[];for(const a of[0,PI/2,PI]){const f=new T.Group();const l=[];const w=4.2,h=4.6;for(let i=0;i<=8;i++){const u=-w/2+i*w/8;l.push([[.4,0,u],[h,0,u],.13]);}for(let i=0;i<=8;i++){const u=.4+i*(h-.4)/8;l.push([[u,0,-w/2],[u,0,w/2],.13])}const m=beams(l,dk);m.scale.y=1;f.add(m);const it=m;it.scale.set(1,5,1);box(1.6,1.2,1.6,dk,[0,0,0],f);f.position.set(4.4*Math.cos(a),64.5,4.4*Math.sin(a));f.rotation.y=-a;g.add(f);fins.push(f)}
 // catch pins
 for(const s of[1,-1]){const p=mesh(new T.CylinderGeometry(.35,.35,1.5,20).rotateZ(PI/2),dk,[s*5,61,0],g)}
 g.userData={st,dk};g.add(engines(env).g);return g}
export function engines(env){const G=new T.Group(),e=enginePos();const m=std({color:0x6b625c,metalness:1,roughness:.32,envMap:env,side:T.DoubleSide});const I=new T.InstancedMesh(bell(),m,33);const M=new T.Matrix4();e.forEach((p,i)=>{M.makeTranslation(p[0],-.9,p[1]);I.setMatrixAt(i,M)});I.frustumCulled=false;I.castShadow=true;G.add(I);
 const pl=[];e.forEach((p,i)=>{pl.push([[p[0],1.4,p[1]],[p[0]*.96,.8,p[1]*.96],.28])});G.add(beams(pl,std({color:0x33343a,metalness:.9,roughness:.4,envMap:env})));return{g:G,m,I}}
export function ship(env){mats();const g=new T.Group();const st=std({map:steelB,metalness:.82,roughness:.36,envMap:env,envMapIntensity:1.5}),tl=std({map:tileT,metalness:.1,roughness:.55,envMap:env,envMapIntensity:.8});
 const pr=[[4.5,0],[4.5,34]];for(let i=1;i<=24;i++){const u=i/24;pr.push([4.5*Math.sqrt(Math.max(0,1-Math.pow(u,1.9))),34+u*17.5])}const pts=pr.map(p=>new T.Vector2(...p));
 mesh(new T.LatheGeometry(pts,64,-PI*.12,PI),st,[0,0,0],g);mesh(new T.LatheGeometry(pts.map(p=>new T.Vector2(p.x*1.004+.01,p.y)),64,PI*.88,PI),tl,[0,0,0],g);
 const flap=(pp,th,x,y,s,rz)=>{const S=new T.Shape(pp.map(p=>new T.Vector2(...p)));const q=new T.ExtrudeGeometry(S,{depth:th,bevelEnabled:true,bevelSize:.12,bevelThickness:.12,bevelSegments:2});q.translate(0,0,-th/2);const f=new T.Group();mesh(q,tl,[0,0,0],f);f.position.set(s*x,y,0);f.scale.x=s;f.rotation.y=0;g.add(f);return f};
 for(const s of[1,-1]){flap([[0,0],[4.2,.6],[4.2,7],[1.2,12.5],[0,13]],.5,4.4,1,s);flap([[0,0],[2.6,1.4],[2.4,4.6],[0,7.5]],.4,3.7,37.5,s)}
 mesh(new T.CircleGeometry(4.5,48).rotateX(PI/2),std({color:0x18191c,metalness:.7,roughness:.5,envMap:env}),[0,.3,0],g);
 const b=bell(),bm=std({color:0x5d5752,metalness:1,roughness:.35,envMap:env,side:T.DoubleSide});for(let i=0;i<3;i++){const a=i*2*PI/3;mesh(b,bm,[1.1*Math.cos(a),-1.2,1.1*Math.sin(a)],g);const c=mesh(b,bm,[2.9*Math.cos(a+1),-1.7,2.9*Math.sin(a+1)],g);c.scale.setScalar(1.7)}
 g.userData={st,tl};return g}
// ---------- plume: additive shell shaded analytically by raymarching a cylinder-ish volume
export function plume(len=140,r0=4.3,r1=9){const m=new T.ShaderMaterial({transparent:true,depthWrite:false,premultipliedAlpha:true,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,side:T.BackSide,uniforms:{t:{value:0},I:{value:1},L:{value:len},r0:{value:r0},r1:{value:r1},cp:{value:new T.Vector3()},hot:{value:1}},
 vertexShader:'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',
 fragmentShader:NOISE+`varying vec3 p;uniform float t,I,L,r0,r1,hot;uniform vec3 cp;
 void main(){vec3 d=normalize(p-cp);float R=r1*1.35;float a=dot(d.xz,d.xz),b=dot(cp.xz,d.xz),c=dot(cp.xz,cp.xz)-R*R,h=b*b-a*c;if(h<0.)discard;h=sqrt(h);float t0=max((-b-h)/a,0.),t1=(-b+h)/a;float ya=(0.-cp.y)/d.y,yb=(-L-cp.y)/d.y;t0=max(t0,min(ya,yb));t1=min(t1,max(ya,yb));if(t1<=t0)discard;
 const int N=26;float ds=(t1-t0)/float(N);vec3 col=vec3(0);for(int i=0;i<N;i++){vec3 q=cp+d*(t0+ds*(float(i)+.5));float y=-q.y/L;float r=length(q.xz);float w=mix(r0,r1,pow(y,.7));float n=fbm(vec3(q.x*.35,q.y*.09+t*22.,q.z*.35));float e=1.-smoothstep(.25,1.,r/(w*(.72+.55*n)));float fl=pow(1.-y,1.25)*(.55+.9*n);
  float k=e*fl;float core=exp(-r*r/(w*w*.16))*pow(1.-y,2.2);float dia=.75+.5*pow(abs(sin(q.y*.33)),6.)*smoothstep(.5,0.,y);
  col+=(vec3(1.,.34,.09)*k*1.25+vec3(1.,.66,.36)*core*2.6*dia+vec3(.45,.28,1.)*e*exp(-y*16.)*.7)*ds;}
 col*=I*.30*hot;gl_FragColor=vec4(col,clamp(1.-exp(-max(col.r,max(col.g,col.b))*1.1),0.,1.)*.92);}`});
 const g=new T.CylinderGeometry(r1*1.4,r1*1.4,len,24,1);g.translate(0,-len/2,0);const x=new T.Mesh(g,m);x.frustumCulled=false;x.onBeforeRender=(r,s,c)=>{x.updateMatrixWorld();m.uniforms.cp.value.copy(c.getWorldPosition(new T.Vector3())).applyMatrix4(x.matrixWorld.clone().invert());m.uniformsNeedUpdate=true};x.renderOrder=20;return x}
// ---------- tower
export function tower(env,h=146){const g=new T.Group();const m=std({color:0x767c84,metalness:.35,roughness:.6,envMap:env,envMapIntensity:1.6});const l=[];const w=6;const n=20,dh=h/n;for(const[sx,sz]of[[1,1],[1,-1],[-1,1],[-1,-1]])l.push([[sx*w,0,sz*w],[sx*w,h,sz*w],1.3]);
 for(let i=0;i<=n;i++){const y=i*dh;for(const s of[1,-1]){l.push([[-w,y,s*w],[w,y,s*w],.7]);l.push([[s*w,y,-w],[s*w,y,w],.7]);if(i<n){l.push([[-w,y,s*w],[w,y+dh,s*w],.42]);l.push([[w,y,s*w],[-w,y+dh,s*w],.42]);l.push([[s*w,y,-w],[s*w,y+dh,w],.42]);l.push([[s*w,y,w],[s*w,y+dh,-w],.42])}}}
 g.add(beams(l,m));box(7,h*.98,7,std({color:0x4b5057,metalness:.2,roughness:.8,envMap:env}),[0,h*.49,0],g);
 box(15,2,15,m,[0,h+1,0],g);mesh(new T.CylinderGeometry(.15,.25,14),m,[3,h+8,3],g);
 // arms
 const arms=[];const C=new T.Group();C.position.set(w+1,0,0);g.add(C);box(5,14,15,m,[-1,0,0],C);for(const s of[1,-1]){const A=new T.Group();A.position.set(1,0,s*6.2);const L=30,ll=[];const u=1.5,v=2.6;for(const[a,b]of[[u,v],[u,-v],[-u,v],[-u,-v]])ll.push([[0,b*1.35,a],[L,b,a],.55]);for(let i=0;i<12;i++){const x0=i*L/12,x1=(i+1)*L/12;for(const a of[u,-u]){ll.push([[x0,-v,a],[x1,v,a],.3]);ll.push([[x0,v,a],[x1,-v,a],.3]);ll.push([[x0,-v,a],[x0,v,a],.3])}for(const b of[v,-v]){ll.push([[x0,b,-u],[x1,b,u],.26]);ll.push([[x0,b,-u],[x0,b,u],.26])}}A.add(beams(ll,m));
  box(L*.8,1.1,1.1,std({color:0x565b62,metalness:.7,roughness:.35,envMap:env}),[L*.56,v+.6,-s*u*.7],A);C.add(A);arms.push(A)}
 g.userData={C,arms,m};return g}
export const setArms=(tw,y,o)=>{tw.userData.C.position.y=y;tw.userData.arms[0].rotation.y=-o;tw.userData.arms[1].rotation.y=o};
// ---------- volumetric smoke box (world space)
export function smoke(sz,ct,dens,{steps=44,shadow=3,ext=.09}={}){const m=new T.ShaderMaterial({transparent:true,depthWrite:false,depthTest:false,side:T.BackSide,premultipliedAlpha:true,blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneMinusSrcAlphaFactor,uniforms:{t:{value:0},A:{value:1},sun:{value:new T.Vector3(1,1,0)},sunC:{value:new T.Color(1,1,1)},amb:{value:new T.Color(.4,.5,.6)},fp:{value:new T.Vector3()},fI:{value:0},bmin:{value:new T.Vector3(...ct).sub(new T.Vector3(...sz).multiplyScalar(.5))},bmax:{value:new T.Vector3(...ct).add(new T.Vector3(...sz).multiplyScalar(.5))},jt:{value:0},rk:{value:new T.Vector4(0,0,0,0)}},
 vertexShader:'varying vec3 p;void main(){vec4 w=modelMatrix*vec4(position,1.);p=w.xyz;gl_Position=projectionMatrix*viewMatrix*w;}',
 fragmentShader:NOISE+`varying vec3 p;uniform float t,A,fI,jt;uniform vec3 sun,sunC,amb,fp,bmin,bmax;uniform vec4 rk;`+dens+`
 void main(){vec3 o=cameraPosition,d=normalize(p-o);vec3 iv=1./d,a=(bmin-o)*iv,b=(bmax-o)*iv,mn=min(a,b),mx=max(a,b);float t0=max(max(mn.x,max(mn.y,mn.z)),0.),t1=min(mx.x,min(mx.y,mx.z));
 // rocket cylinder occlusion rk: x,z,radius,ybottom
 if(rk.z>0.){vec2 q=o.xz-rk.xy;float A2=dot(d.xz,d.xz),B=dot(q,d.xz),C=dot(q,q)-rk.z*rk.z,h=B*B-A2*C;if(h>0.){float th=(-B-sqrt(h))/A2;if(th>0.&&o.y+d.y*th>rk.w)t1=min(t1,th);}}
 if(d.y<0.)t1=min(t1,-o.y/d.y);if(t1<=t0)discard;
 float j=fract(sin(dot(gl_FragCoord.xy,vec2(12.9898,78.233))+jt)*43758.5453);float ds=(t1-t0)/${steps}.;float T=1.;vec3 L=vec3(0);
 for(int i=0;i<${steps};i++){vec3 q=o+d*(t0+ds*(float(i)+j));float r=D(q);if(r>.004){float s=0.;for(int k=0;k<${shadow};k++)s+=D(q+sun*(float(k)*9.+4.))*9.;float sh=exp(-s*${ext.toFixed(3)}*.8);float pw=1.-.55*exp(-r*2.5);
  vec3 f=fp-q;float fd=length(f);vec3 li=sunC*sh*(.35+.75*pw)+amb*(.5+.5*clamp(q.y/60.,0.,1.))+vec3(1.,.47,.17)*fI*exp(-fd*.028)/(1.+fd*fd*.0006);
  float e=1.-exp(-r*${ext.toFixed(3)}*ds);L+=T*e*li;T*=1.-e;if(T<.01)break;}}
 gl_FragColor=vec4(L,1.-T);}`});
 const x=new T.Mesh(new T.BoxGeometry(...sz),m);x.position.set(...ct);x.renderOrder=30;x.frustumCulled=false;return x}
