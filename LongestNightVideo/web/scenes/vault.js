import {T,NOISE,rnd,ss,clamp,lerp,eo,eio,ein,expo,BEAT,BAR,W,H,R} from '../engine.js';
import {std,mesh,box,envs,draw,envFrom,beams,canvasTex} from './common.js';
let S;const NX=10,NY=10,P=2.3;
export function initVault(){const es=new T.Scene();es.background=new T.Color(.01,.013,.018);const pl=(c,p,w,h)=>{const m=new T.Mesh(new T.PlaneGeometry(w,h),new T.MeshBasicMaterial({color:c,side:T.DoubleSide}));m.position.set(...p);m.lookAt(0,0,0);es.add(m)};pl(new T.Color(6,7,9),[-9,9,9],10,2.5);pl(new T.Color(2.5,3.6,6),[12,2,8],2,12);pl(new T.Color(4,1.2,.7),[0,-10,6],12,1.5);envFrom(es,'vault');
 const s=new T.Scene();s.background=new T.Color(.003,.004,.006);s.fog=new T.Fog(new T.Color(.003,.004,.006),26,62);const st=std({color:0x6a717c,metalness:.92,roughness:.34,envMap:envs.vault,envMapIntensity:1.25}),dk=std({color:0x2a2e35,metalness:.8,roughness:.42,envMap:envs.vault}),ch=std({color:0x9aa1ab,metalness:1,roughness:.22,envMap:envs.vault,envMapIntensity:1.3});
 // wall with holes
 const sh=new T.Shape();const X=NX*P/2,Y=NY*P/2;sh.moveTo(-X-20,-Y-8);sh.lineTo(X+20,-Y-8);sh.lineTo(X+20,Y+8);sh.lineTo(-X-20,Y+8);const cs=[];for(let i=0;i<NX;i++)for(let j=0;j<NY;j++){const x=(i-(NX-1)/2)*P,y=(j-(NY-1)/2)*P;const h=new T.Path();h.absarc(x,y,.96,0,Math.PI*2,true);sh.holes.push(h);cs.push([x,y,i,j])}
 const wall=mesh(new T.ExtrudeGeometry(sh,{depth:.5,bevelEnabled:true,bevelSize:.03,bevelThickness:.04,bevelSegments:2,curveSegments:36}),dk,[0,0,-.5],s);
 const n=cs.length;const inst=(g,m)=>{const I=new T.InstancedMesh(g,m,n);I.frustumCulled=false;I.castShadow=I.receiveShadow=true;s.add(I);return I};
 const door=inst(new T.LatheGeometry([[0,0],[.78,0],[.9,.05],[.93,.12],[.93,.3],[0,.3]].map(p=>new T.Vector2(...p)).reverse(),48).rotateX(Math.PI/2),st);
 const ringI=inst(new T.TorusGeometry(.62,.045,12,48),new T.MeshBasicMaterial({color:0xffffff,toneMapped:false}));
 const hub=inst(new T.CylinderGeometry(.2,.24,.24,24).rotateX(Math.PI/2),ch);
 const sp=new T.BoxGeometry(1.0,.075,.09);const sp1=inst(sp,ch),sp2=inst(sp,ch),sp3=inst(sp,ch);
 const gl=inst(new T.CircleGeometry(.95,40),new T.MeshBasicMaterial({color:0xffffff,map:canvasTex(256,256,(x,w)=>{const g=x.createRadialGradient(w/2,w/2,0,w/2,w/2,w/2);g.addColorStop(0,'#fff');g.addColorStop(.35,'#9cc');g.addColorStop(1,'#123');x.fillStyle=g;x.fillRect(0,0,w,w)})}));
 const l=new T.DirectionalLight(0xdfe9ff,4.5);l.position.set(-8,12,14);l.castShadow=true;Object.assign(l.shadow.camera,{left:-18,right:18,top:18,bottom:-18,near:1,far:50});l.shadow.mapSize.set(3072,3072);l.shadow.bias=-.001;s.add(l);
 S={s,cs,door,ringI,hub,sp:[sp1,sp2,sp3],gl,cam:new T.PerspectiveCamera(38,W/H,.1,200)}}
// opening order: diagonal waves; count on beats
export const vaultFrac=b=>{let c=0;for(const[x,y,i,j]of S.cs)c+=b>=T0(i,j)?1:0;return c/100};
const T0=(i,j)=>{const d=(i+(9-j))/18;const w=Math.floor(d*5.999);return .75+w*.75+rnd(i*7+j*31)*.32};
export function vaultShot(tg,j_,t,ts,v=0){const b=v?3.6+t/BEAT*3.0:t/BEAT;const M=new T.Matrix4(),A=new T.Matrix4(),B=new T.Matrix4(),c=new T.Color();
 S.cs.forEach(([x,y,i,j],k)=>{const u=b-T0(i,j);const spin=eo(clamp(u/.7))*Math.PI*1.35+(u<0?Math.sin(ts*1.1+k)*.05:0);const op=u>.25?eo(clamp((u-.25)/1.1))*(1.9+rnd(k)*.25):0;
  // hinge at left edge
  A.makeTranslation(x-.93,y,0).multiply(B.makeRotationY(-op)).multiply(B.makeTranslation(.93,0,-.1));S.door.setMatrixAt(k,A);
  M.copy(A).multiply(B.makeTranslation(0,0,.31));S.ringI.setMatrixAt(k,M);M.copy(A).multiply(B.makeTranslation(0,0,.40));S.hub.setMatrixAt(k,M);
  S.sp.forEach((s,q)=>{M.copy(A).multiply(B.makeTranslation(0,0,.42)).multiply(B.makeRotationZ(spin+q*Math.PI/3));s.setMatrixAt(k,M)});
  if(u<0)c.setRGB(1.5,.16,.07).multiplyScalar(.75+.25*Math.sin(ts*3+k*1.7));else c.setRGB(.5,1.7,1.35).multiplyScalar(1+3*Math.exp(-u*4));S.ringI.setColorAt(k,c);
  const li=u<.2?0:clamp((u-.2)/.5);c.setRGB(.55,1.5,1.25).multiplyScalar(li*(.75+2.6*Math.exp(-(u-.2)*2.6)));S.gl.setColorAt(k,c);M.makeTranslation(x,y,-.42);S.gl.setMatrixAt(k,M)});
 for(const m of[S.door,S.ringI,S.hub,...S.sp,S.gl]){m.instanceMatrix.needsUpdate=true;if(m.instanceColor)m.instanceColor.needsUpdate=true}
 const C=S.cam;const k=t/(2*BAR);if(v==0){C.fov=40;const e=eio(clamp(k*1.02));C.position.set(lerp(-11.5,-15,e),lerp(5.2,-3.0,e),lerp(9,33,e));C.lookAt(lerp(-6.8,-8.4,e),lerp(6.2,.3,e),0)}else{C.fov=34;C.position.set(-13+t*3,-12,17);C.lookAt(0,1,0)}
 draw(S.s,C,tg,j_)}
