import {T,R,W,H,VS,NOISE} from '../engine.js';
import {HDRLoader} from 'three/addons/loaders/HDRLoader.js';
export const envs={};
export async function loadEnv(k,u){const t=await new HDRLoader().loadAsync('tex/'+u);t.mapping=T.EquirectangularReflectionMapping;const p=new T.PMREMGenerator(R);envs[k]=p.fromEquirectangular(t).texture;envs[k+'_eq']=t;p.dispose()}
export function envFrom(scene,k){const p=new T.PMREMGenerator(R);envs[k]=p.fromScene(scene,0).texture;p.dispose();return envs[k]}
export function draw(scene,cam,tg,j,clear=true){cam.aspect=W/H;cam.setViewOffset(W,H,j[0],-j[1],W,H);cam.updateProjectionMatrix();R.setRenderTarget(tg);const a=R.autoClear;R.autoClear=clear;R.render(scene,cam);R.autoClear=a}
export const std=(o)=>new T.MeshStandardMaterial(o), phys=o=>new T.MeshPhysicalMaterial(o);
export const mesh=(g,m,p=[0,0,0],par)=>{const x=new T.Mesh(g,m);x.position.set(...p);x.castShadow=x.receiveShadow=true;par&&par.add(x);return x};
export const box=(w,h,d,m,p,par)=>mesh(new T.BoxGeometry(w,h,d),m,p,par);
export function canvasTex(w,h,fn,srgb=true,rep=true){const c=document.createElement('canvas');c.width=w;c.height=h;fn(c.getContext('2d'),w,h);const t=new T.CanvasTexture(c);t.colorSpace=srgb?T.SRGBColorSpace:T.NoColorSpace;if(rep)t.wrapS=t.wrapT=T.RepeatWrapping;t.anisotropy=8;return t}
export const beams=(list,mat)=>{const g=new T.BoxGeometry(1,1,1),I=new T.InstancedMesh(g,mat,list.length);const m=new T.Matrix4(),q=new T.Quaternion(),up=new T.Vector3(0,1,0);list.forEach(([a,b,w],i)=>{const A=new T.Vector3(...a),B=new T.Vector3(...b),d=B.clone().sub(A),L=d.length();q.setFromUnitVectors(up,d.normalize());m.compose(A.add(B).multiplyScalar(.5),q,new T.Vector3(w,L,w));I.setMatrixAt(i,m)});I.castShadow=I.receiveShadow=true;I.frustumCulled=false;return I};
export {T};
