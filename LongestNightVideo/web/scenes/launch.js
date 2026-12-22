import {T,NOISE,rnd,ss,clamp,lerp,eo,eio,ein,BEAT,BAR,H,W} from '../engine.js';
import {std,mesh,box,envs,draw,beams,canvasTex} from './common.js';
import {booster,ship,engines,plume,tower,setArms,smoke,enginePos} from './rocket.js';
const V=(...a)=>new T.Vector3(...a);
let E,L,C;const SUN=V(.66,.46,.62).normalize();
function skyDome(){const m=new T.ShaderMaterial({side:T.BackSide,depthWrite:false,uniforms:{sun:{value:SUN.clone()},warm:{value:0}},vertexShader:'varying vec3 p;void main(){p=position;gl_Position=projectionMatrix*modelViewMatrix*vec4(position,1.);}',fragmentShader:NOISE+`varying vec3 p;uniform vec3 sun;uniform float warm;void main(){vec3 d=normalize(p);float h=max(d.y,0.);vec3 c=mix(vec3(.62,.74,.88),vec3(.085,.22,.52),pow(clamp(h*1.25,0.,1.),.55));c=mix(c,vec3(1.,.80,.58),exp(-h*9.)*(.35+.3*warm));c=mix(c,mix(vec3(.62,.30,.12),vec3(.045,.075,.17),smoothstep(0.,.75,h))*.9,warm);float m=max(dot(d,sun),0.);c+=vec3(1.,.82,.6)*(pow(m,9.)*.32+pow(m,120.)*.9+smoothstep(.9995,.9998,m)*(60.+90.*warm)+warm*(pow(m,40.)*vec3(.9,.5,.2)+pow(m,700.)*vec3(6.,4.,2.)));
 vec2 q=d.xz/(d.y+.12);float n=fbm(vec3(q*1.1+vec2(3.,1.),2.));float w=fbm(vec3(q.x*.7,q.y*3.2,5.));float cl=smoothstep(.50,.80,n*.55+w*.5)*smoothstep(.0,.18,h);c=mix(c,vec3(1.,.97,.93)*1.05,cl*.6);gl_FragColor=vec4(c*.95,1.);}`});const x=new T.Mesh(new T.SphereGeometry(6000,64,40),m);x.frustumCulled=false;return x}
function groundMesh(){const t=canvasTex(1024,1024,(x,w,h)=>{x.fillStyle='#6d6656';x.fillRect(0,0,w,h);for(let i=0;i<9000;i++){const v=rnd(i*3.1);x.fillStyle=v>.5?`rgba(120,112,92,.18)`:`rgba(58,64,48,.2)`;x.beginPath();x.arc(rnd(i)*w,rnd(i+.5)*h,2+rnd(i*7)*16,0,7);x.fill()}});t.repeat.set(26,26);const g=mesh(new T.CircleGeometry(5000,64).rotateX(-Math.PI/2),std({map:t,roughness:1,envMap:envs.sky,envMapIntensity:.5,color:0xb9c0a8}),[0,0,0]);return g}
function sunLight(s,sz=110,ty=60){const l=new T.DirectionalLight(0xffdfba,5.0);l.position.copy(SUN).multiplyScalar(300).add(V(0,ty,0));l.target.position.set(0,ty,0);l.castShadow=true;const c=l.shadow.camera;c.left=-sz;c.right=sz;c.top=sz;c.bottom=-sz;c.near=50;c.far=700;l.shadow.mapSize.set(2048,2048);l.shadow.bias=-.0006;l.shadow.normalBias=.12;s.add(l,l.target);return l}
function stack(env){const g=new T.Group();const b=booster(env);g.add(b);const s=ship(env);s.position.y=73;g.add(s);return{g,b,s}}
export async function initLaunch(){
 const es=new T.Scene();es.add(skyDome());const gr=new T.Mesh(new T.CircleGeometry(4000,40).rotateX(-Math.PI/2),new T.MeshBasicMaterial({color:new T.Color(.17,.15,.12)}));gr.position.y=-20;es.add(gr);const {envFrom}=await import('./common.js');envFrom(es,'sky');
 // dark env for engines
 const ds=new T.Scene();ds.background=new T.Color(.004,.006,.01);const sl=(c,p,w,h)=>{const m=new T.Mesh(new T.PlaneGeometry(w,h),new T.MeshBasicMaterial({color:c,side:T.DoubleSide}));m.position.set(...p);m.lookAt(0,0,0);ds.add(m)};sl(new T.Color(.7,1.0,1.6),[9,-1,4],3,10);sl(new T.Color(1.5,.8,.4),[-9,-1,-5],2,9);sl(new T.Color(.25,.4,.7),[0,9,0],5,5);envFrom(ds,'pad');
 // --- engine bay scene
 {const s=new T.Scene();const g=new T.Group();s.add(g);const en=engines(envs.pad);g.add(en.g);
  mesh(new T.CylinderGeometry(4.55,4.62,14,96,1,true),std({color:0x4a4c52,metalness:.9,roughness:.36,envMap:envs.pad,side:T.DoubleSide}),[0,6.4,0],g);mesh(new T.CircleGeometry(4.6,64).rotateX(Math.PI/2),std({color:0x1b1c20,metalness:.8,roughness:.5,envMap:envs.pad}),[0,1.3,0],g);
  const pos=enginePos();const gl=[];const pm=()=>new T.ShaderMaterial({transparent:true,blending:T.AdditiveBlending,depthWrite:false,side:T.DoubleSide,uniforms:{I:{value:0},t:{value:0},s:{value:0}},vertexShader:'varying vec3 p;varying vec3 n,v;void main(){p=position;vec4 m=modelViewMatrix*vec4(position,1.);n=normalMatrix*normal;v=-m.xyz;gl_Position=projectionMatrix*m;}',fragmentShader:NOISE+`varying vec3 p,n,v;uniform float I,t,s;void main(){float y=-p.y/16.;float f=pow(abs(dot(normalize(n),normalize(v))),1.6);float q=fbm(vec3(p.x*3.+s,p.y*.7+t*30.,p.z*3.));vec3 c=mix(vec3(.55,.5,1.),vec3(1.,.42,.12),smoothstep(0.,.25,y));c=mix(c,vec3(1.,.7,.45),q*.5);gl_FragColor=vec4(c*I*f*(.4+q*1.2)*pow(1.-y,1.6)*(1.+3.*exp(-y*26.)),1.);}`});
  const cg=new T.CylinderGeometry(.5,.95,16,28,24,true);cg.translate(0,-8,0);const dg=new T.CircleGeometry(.46,32).rotateX(Math.PI/2);
  pos.forEach((p,i)=>{const m=pm();m.uniforms.s.value=i*3.7;const c=new T.Mesh(cg,m);c.position.set(p[0],-.92,p[1]);c.renderOrder=5;g.add(c);const d=new T.Mesh(dg,new T.MeshBasicMaterial({color:0,side:T.DoubleSide}));d.position.set(p[0],-.35,p[1]);g.add(d);gl.push([m,d.material,p[2],p])});
  const ls=[];for(let k=0;k<3;k++){const l=new T.PointLight(0xff9a50,0,60,1.4);l.position.set([0,2.4,-3.4][k],-3.2,[0,0,2][k]);s.add(l);ls.push(l)}
  const fog=new T.Mesh(new T.PlaneGeometry(2,2),new T.ShaderMaterial({transparent:true,depthTest:false,depthWrite:false,blending:T.AdditiveBlending,uniforms:{t:{value:0},I:{value:0}},vertexShader:'varying vec2 u;void main(){u=uv;gl_Position=vec4(position.xy,0.,1.);}',fragmentShader:NOISE+`varying vec2 u;uniform float t,I;void main(){vec2 q=(u-.5)*vec2(1.78,1.);float a=fbm(vec3(q*2.6+vec2(t*.22,-t*.3),t*.35));float b=fbm(vec3(q*5.+a*2.,t*.6));float n=smoothstep(.35,.95,a*.6+b*.6);vec3 c=mix(vec3(.05,.075,.12),vec3(1.5,.62,.22)*2.2,clamp(I,0.,1.));gl_FragColor=vec4(c*n*(.45+I*(1.-.6*length(q))),1.);}`}));fog.frustumCulled=false;fog.renderOrder=50;s.add(fog);
  E={s,g,gl,ls,fog,cam:new T.PerspectiveCamera(46,W/H,.1,200)}}
 // --- launch
 {const s=new T.Scene();s.fog=new T.Fog(new T.Color(.66,.70,.74),120,1700);s.add(skyDome(),groundMesh());const st=stack(envs.sky);s.add(st.g);const tw=tower(envs.sky);tw.position.set(-22,0,0);s.add(tw);const tw2=tower(envs.sky);tw2.position.set(-330,0,-260);s.add(tw2);sunLight(s,120,70);
  const tk=std({color:0xd8dadd,roughness:.5,metalness:.2,envMap:envs.sky});for(let i=0;i<7;i++)mesh(new T.CylinderGeometry(6,6,26,32),tk,[-120-i*15,13,-120+(i%2)*14],s);
  const mount=std({color:0x44474c,metalness:.5,roughness:.6,envMap:envs.sky});box(22,3,22,mount,[0,16.5,0],s);for(const a of[1,-1])for(const b of[1,-1])box(2.4,17,2.4,mount,[a*9,8,b*9],s);
  const pl=plume(150,4.4,11);st.g.add(pl);
  const sm=smoke([620,150,560],[0,75,0],`uniform float V;float D(vec3 q){float r=length(q.xz);float R=22.+V*170.;float h=10.+V*26.*smoothstep(R*1.15,R*.55,r)*smoothstep(0.,70.,r)+V*9.;float n=fbm(vec3(q.x*.030,q.y*.034-V*2.6,q.z*.030)+vec3(-q.x,0.,-q.z)/max(r,1.)*V*1.8);float n2=fbm(q*.10+vec3(0.,-V*7.,0.));float e=smoothstep(1.,.45,r/R+ .55*(.5-n)*2.)*smoothstep(1.,.25,q.y/h+(.5-n)*1.3);return clamp((e-.34)*3.2+(n2-.5)*2.6*step(.02,e),0.,1.)*step(.05,e);}`,{steps:46,shadow:3,ext:.12});sm.material.uniforms.V={value:0};sm.material.uniforms.sun.value.copy(SUN);sm.material.uniforms.sunC.value.setRGB(1.0,.80,.60);sm.material.uniforms.amb.value.setRGB(.075,.105,.165);s.add(sm);
  const fl=new T.PointLight(0xff8a3c,0,400,1.2);s.add(fl);
  L={s,st,tw,pl,sm,fl,cam:new T.PerspectiveCamera(30,W/H,1,9000)}}
 // --- catch
 {const s=new T.Scene();s.fog=new T.Fog(new T.Color(.66,.70,.74),120,1700);const sd=skyDome();s.add(sd,groundMesh());const b=booster(envs.sky);s.add(b);const tw=tower(envs.sky);tw.position.set(-22,0,0);s.add(tw);sunLight(s,70,95);const pl=plume(75,2.2,5.5);b.add(pl);
  const sm=smoke([360,60,360],[0,30,0],`uniform float V;float D(vec3 q){float r=length(q.xz);float n=fbm(vec3(q.x*.034,q.y*.05-V,q.z*.034)+vec3(-q.x,0.,-q.z)/max(r,1.)*V*1.4);float e=smoothstep(1.,.3,r/150.+(.5-n))*smoothstep(1.,.1,q.y/42.+(.5-n)*1.5);return clamp((e-.4)*2.2,0.,1.);}`,{steps:30,shadow:2,ext:.05});sm.material.uniforms.V={value:0};sm.material.uniforms.sun.value.copy(SUN);sm.material.uniforms.sunC.value.setRGB(1.2,1.0,.8);sm.material.uniforms.amb.value.setRGB(.34,.4,.5);s.add(sm);
  const sh=ship(envs.sky);s.add(sh);const spl=plume(46,1.9,3.6);sh.add(spl);C={s,sd,b,tw,pl,sm,sh,spl,cam:new T.PerspectiveCamera(30,W/H,1,9000)}}
}
// t in beats relative to ignition; I: 0..1 ring intensities
export function engineShot(tg,j,t,ts){const b=t/BEAT;const on=k=>b<k?0:(1.6*Math.exp(-(b-k)*3.2)+1)*(1+.12*Math.sin(ts*91+k)+.08*Math.sin(ts*57));let sum=0;
 E.gl.forEach(([m,d,r,p],i)=>{const jit=r?rnd(i*7.7)*.10-.07:-.05;const v=b-jit<r?0:on(r+jit);m.uniforms.I.value=v*.9;m.uniforms.t.value=ts;d.color.setRGB(v*9,v*6.2,v*4.4);sum+=v/33});
 E.ls.forEach((l,k)=>{l.intensity=sum*260});E.fog.material.uniforms.t.value=ts*1.2;E.fog.material.uniforms.I.value=sum*.85;
 const k=clamp(b,0,4);const sh=sum*.055;const a=.62+ts*.018;const push=b<0?0:ein(k/4)*3.2;const y=-13.4+push-(b<0?(b+4)*-.1:0);E.cam.position.set(Math.sin(a)*4.2+(Math.sin(ts*83)+Math.sin(ts*131))*sh,y,Math.cos(a)*4.2+Math.sin(ts*107)*sh);E.cam.up.set(Math.sin(a+.9),0,Math.cos(a+.9));E.cam.lookAt(0,0,0);E.cam.fov=50;draw(E.s,E.cam,tg,j)}
export function launchShot(tg,j,t,ts,v=0){const alt=v?20+(t+.25)**2*9.5+t*6:34+t*17+t*t*10;L.st.g.position.set(0,alt,0);L.pl.material.uniforms.t.value=ts;L.pl.material.uniforms.I.value=1.25*(1+.08*Math.sin(ts*70));const U=L.sm.material.uniforms;U.V.value=.42+t*.30;U.t.value=ts;U.jt.value=ts*7.13;U.fp.value.set(0,Math.min(alt-10,40),6);U.fI.value=15*Math.exp(-Math.max(0,alt-70)*.006);U.rk.value.set(0,0,4.6,alt);L.fl.position.set(0,Math.max(6,alt-30),0);L.fl.intensity=700;setArms(L.tw,100,.55);
 const sh=.25*Math.exp(-t*.3);const c=L.cam;
 if(v==0){c.fov=36;c.position.set(118+t*5,8,250-t*8);c.lookAt(-34+Math.sin(ts*61)*sh,76+t*20+Math.sin(ts*73)*sh,0)}
 else{c.fov=36;const y=alt;c.position.set(40,y-22,66);c.lookAt(Math.sin(ts*61)*.5,y-4+t*3+Math.sin(ts*73)*.5,0)}
 c.up.set(0,1,0);draw(L.s,c,tg,j)}
// catch: k = progress of real(slow) time in beats ; contact at beat 4
export function catchShot(tg,j,t,ts,v=0){C.sd.material.uniforms.warm.value=0;C.b.visible=true;C.sh.visible=false;const b=t/BEAT;const u=clamp(b/4);const y=lerp(26,0,1-Math.pow(1-u,2.1));const base=38;C.b.position.set((1-u)*3.2,base+y-(b>4?.35*(1-Math.exp(-(b-4)*2.4)*Math.cos((b-4)*3.4)):0),0);C.b.rotation.z=(1-u)*.035;C.b.rotation.y=.5;const o=lerp(.40,.045,eio(clamp((b-1.6)/2.4)));setArms(C.tw,base+58.4,o);
 const off=b<4?1:Math.exp(-(b-4)*2.6);C.pl.material.uniforms.t.value=ts*.45;C.pl.material.uniforms.I.value=1.5*off;C.pl.visible=off>.01;const U=C.sm.material.uniforms;U.V.value=1+ts*.05;U.jt.value=ts*7.13;U.rk.value.set(0,0,0,0);U.fp.value.set(0,20,0);U.fI.value=1.0*off;C.sm.visible=v==0;
 const c=C.cam;if(v==0){c.fov=38;const a=lerp(1.40,.86,b/8);const r=88-b*2.4;c.position.set(Math.sin(a)*r,70-b*1.0,Math.cos(a)*r);c.lookAt(-7,90-b*.2,1)}else{c.fov=50;c.position.set(30-b*1.2,40+b*1.5,34);c.lookAt(-6,88,0)}
 draw(C.s,c,tg,j)}
export const LS={get E(){return E},get L(){return L},get C(){return C}};

// Ship 43: contact at beat 5. ship is 52 m tall, caught below the forward flaps
export function shipShot(tg,j,t,ts){C.sd.material.uniforms.warm.value=0;const b=t/BEAT,K=4;C.b.visible=false;C.sh.visible=true;C.sm.visible=false;const u=clamp(b/K);const y=lerp(24,0,1-Math.pow(1-u,2.0));const base=62;C.sh.position.set((1-u)*2.4,base+y-(b>K?.35*(1-Math.exp(-(b-K)*2.2)*Math.cos((b-K)*3.2)):0),0);C.sh.rotation.set(0,-1.62,(1-u)*.03);const o=lerp(.42,.05,eio(clamp((b-1.4)/2.6)));setArms(C.tw,base+33,o);
 const off=b<K?1:Math.exp(-(b-K)*2.6);C.spl.material.uniforms.t.value=ts*.45;C.spl.material.uniforms.I.value=1.5*off;C.spl.visible=off>.01;
 const c=C.cam,k=b/10;c.fov=38;const a=lerp(1.02,1.42,k),r=lerp(76,66,k);c.position.set(Math.sin(a)*r,lerp(58,66,k),Math.cos(a)*r);c.lookAt(-7,lerp(86,88,k),lerp(3,5,k)+3);draw(C.s,c,tg,j)}

// backlit: the ship hangs in the arms and slides off the sun disc
export function heroShot(tg,j,t,ts){shipPose();const b=t/BEAT;const c=C.cam;C.sd.material.uniforms.warm.value=1;const k=b/4;const az=Math.atan2(SUN.x,SUN.z)+Math.PI+lerp(.006,-.062,ss(0,1,k));const r=lerp(150,140,k);const el=Math.asin(SUN.y);const y0=lerp(105,108,k);c.fov=lerp(34,32,k);c.position.set(Math.sin(az)*r,y0-Math.tan(el)*r,Math.cos(az)*r);c.lookAt(0,lerp(90,92,k),0);draw(C.s,c,tg,j)}
function shipPose(){C.b.visible=false;C.sh.visible=true;C.sm.visible=false;C.spl.visible=false;C.sh.position.set(0,62-.35,0);C.sh.rotation.set(0,-1.62,0);setArms(C.tw,95,.05)}
