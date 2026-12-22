import {T,NOISE,rnd,ss,clamp,lerp,eo,eio,ein,BEAT,BAR,W,H} from '../engine.js';
import {std,mesh,box,envs,draw,envFrom} from './common.js';
let S;
export function initChip(){const es=new T.Scene();es.background=new T.Color(.012,.016,.026);const pl=(c,p,w,h)=>{const m=new T.Mesh(new T.PlaneGeometry(w,h),new T.MeshBasicMaterial({color:c,side:T.DoubleSide}));m.position.set(...p);m.lookAt(0,0,0);es.add(m)};pl(new T.Color(3.2,1.9,1.0),[14,6,-10],16,3);pl(new T.Color(.7,1.3,2.6),[-14,7,-4],14,3);pl(new T.Color(1.2,1.4,1.8),[0,14,0],10,2);envFrom(es,'chip');
 const s=new T.Scene();s.fog=new T.FogExp2(new T.Color(.006,.010,.018),.0125);s.background=new T.Color(.004,.007,.013);
 const gm=new T.ShaderMaterial({uniforms:{t:{value:0},pw:{value:1},cp:{value:new T.Vector3()}},vertexShader:'varying vec3 w;void main(){vec4 q=modelMatrix*vec4(position,1.);w=q.xyz;gl_Position=projectionMatrix*viewMatrix*q;}',fragmentShader:`varying vec3 w;uniform float t,pw;uniform vec3 cp;float h(float x){return fract(sin(x*127.1)*43758.5453);}float h2(vec2 p){return fract(sin(dot(p,vec2(127.1,311.7)))*43758.5453);}
 float ln(float x,float wd){float f=abs(fract(x)-.5);float a=fwidth(x);return smoothstep(wd+a,wd-a*.2,f)*min(1.,wd*2.2/max(a,1e-4));}
 void main(){vec3 c=vec3(.007,.009,.014);float d=length(w-cp);
 // z lanes
 float lx=w.x*2.;float id=floor(lx);float on=step(.35,h(id));float l=ln(lx,.09)*on;float sp=8.+h(id+3.)*26.;float ph=fract(w.z*.018*(.6+h(id+7.))+t*sp*.018+h(id+1.));float pul=pow(ph,22.)*7.+pow(ph,5.)*.5;vec3 cc=mix(vec3(1.,.46,.16),vec3(.30,.72,1.),step(.6,h(id+11.)));
 c+=l*(vec3(.16,.085,.045)+cc*pul*pw);
 float lz=w.z*2.;float iz=floor(lz);float lb=ln(lz,.07)*step(.72,h(iz+50.))*step(.4,h2(vec2(floor(w.x/6.),iz)));float p2=fract(w.x*.03+t*(.4+h(iz))*(h(iz+2.)>.5?1.:-1.)+h(iz+9.));c+=lb*(vec3(.07,.05,.04)+vec3(.3,.72,1.)*pow(p2,26.)*5.*pw);
 vec2 v=fract(w.xz*2.)-.5;float vd=length(v);float vi=step(.86,h2(floor(w.xz*2.)));float aa=fwidth(w.x*2.);c+=vi*smoothstep(.22+aa,.22-aa,vd)*vec3(.55,.34,.18)*.5;
 float f=1.-exp(-pow(d*.0125,2.));gl_FragColor=vec4(mix(c,vec3(.006,.010,.018),f),1.);}`});
 const g=new T.Mesh(new T.PlaneGeometry(420,900).rotateX(-Math.PI/2),gm);g.position.z=-300;s.add(g);
 // blocks
 const N=3400,bg=new T.BoxGeometry(1,1,1);const mt=std({color:0xffffff,metalness:.88,roughness:.30,envMap:envs.chip,envMapIntensity:1.6});const top=new T.MeshBasicMaterial({color:0xffffff});
 mt.onBeforeCompile=q=>{q.uniforms.t=gm.uniforms.t;q.vertexShader=q.vertexShader.replace('#include <common>','#include <common>\nvarying vec3 lw;varying vec3 ln2;varying float sd;').replace('#include <begin_vertex>','#include <begin_vertex>\n{vec4 q=modelMatrix*instanceMatrix*vec4(position,1.);lw=q.xyz;ln2=normal;sd=fract(sin(dot(vec2(instanceMatrix[3].x,instanceMatrix[3].z),vec2(12.98,78.23)))*43758.5);}');
  q.fragmentShader=q.fragmentShader.replace('#include <common>','#include <common>\nvarying vec3 lw;varying vec3 ln2;varying float sd;uniform float t;').replace('#include <emissivemap_fragment>',`{vec2 u=abs(ln2.y)>.5?lw.xz*3.:(abs(ln2.x)>.5?lw.zy:lw.xy)*vec2(3.,5.);vec2 c=floor(u);vec2 f=abs(fract(u)-.5);float h=fract(sin(dot(c,vec2(127.1,311.7))+sd*71.)*43758.5453);float a=max(fwidth(u.x),fwidth(u.y));float vis=1.-smoothstep(.35,1.2,a);float on=step(.80,h)*step(.5,fract(h*17.+t*(.6+sd)));float w=(1.-smoothstep(.26,.34,max(f.x,f.y)));vec3 k=mix(vec3(1.,.5,.2),vec3(.35,.75,1.),step(.55,sd));float side=1.-step(.5,abs(ln2.y));
   totalEmissiveRadiance+=k*(on*w*vis*1.5*side+.05*side*(1.-vis));float gr=smoothstep(.40,.5,max(f.x,f.y));diffuseColor.rgb*=1.-.55*gr*vis;}`)};
 const I=new T.InstancedMesh(bg,mt,N);const M=new T.Matrix4(),q=new T.Quaternion(),col=new T.Color();let n=0;for(let i=0;n<N&&i<12000;i++){const x=Math.round((rnd(i*1.3)-.5)*150/1.5)*1.5,z=-rnd(i*2.7)*520+20;if(Math.abs(x)<2.2)continue;const near=Math.abs(x)<8;const w=1.0+rnd(i*3.1)*(near?1.2:4),d=1+rnd(i*4.3)*(near?3:6);const h=(near?.4+rnd(i*5.9)*2.6:.5+Math.pow(rnd(i*5.9),2.2)*9);M.compose(new T.Vector3(x+(x>0?w/2:-w/2),h/2,z),q,new T.Vector3(w,h,d));I.setMatrixAt(n,M);const k=rnd(i*8.1);col.setRGB(...(k<.25?[.62,.34,.18]:k<.6?[.12,.14,.18]:[.24,.27,.33]));I.setColorAt(n,col);n++}I.count=n;I.frustumCulled=false;s.add(I);
 const l=new T.DirectionalLight(0xffc890,1.3);l.position.set(6,5,-8);s.add(l);const l2=new T.DirectionalLight(0x7fb4ff,1.0);l2.position.set(-6,7,-3);s.add(l2);
 S={s,gm,I,cam:new T.PerspectiveCamera(62,W/H,.05,700)}}
export function chipShot(tg,j,t,ts,v=0){const b=t/BEAT;S.gm.uniforms.t.value=ts*1.0;const c=S.cam;c.up.set(0,1,0);
 if(v==0){const k=t/(2*BAR);// fast rush then climb
  const z=-(t*24+ein(k)*90);const cl=eio(clamp((b-3.4)/3.2));const y=lerp(1.25,26,cl);const x=Math.sin(t*1.1)*.5;c.fov=lerp(74,50,cl);c.position.set(x+cl*4,y,z);c.up.set(Math.sin(t*1.3)*.10*(1-cl),1,0);c.lookAt(x*.4,lerp(1.5,-8,cl),z-lerp(12,34,cl))}
 else{c.fov=40;c.position.set(0,58,-150-t*30);c.up.set(0,0,-1);c.lookAt(0,0,-150-t*30)}
 S.gm.uniforms.cp.value.copy(c.position);draw(S.s,c,tg,j)}
