import * as T from 'three';
const _q=new URLSearchParams(location.search);const _s=+(_q.get('s')||1);export const RW=Math.round(1920*_s),RH=Math.round(1080*_s),FORCE=+(_q.get('n')||0);export const W=1920,H=1080,FPS=30,A0=119.93,DROP=131.543-A0,BEAT=60/103.31,BAR=BEAT*4;
export const bar=n=>DROP+n*BAR, beat=n=>DROP+n*BEAT;
export const clamp=(x,a=0,b=1)=>Math.min(b,Math.max(a,x)), lerp=(a,b,t)=>a+(b-a)*t;
export const ss=(a,b,x)=>{x=clamp((x-a)/(b-a));return x*x*(3-2*x)}, eo=x=>1-Math.pow(1-clamp(x),4), eio=x=>{x=clamp(x);return x<.5?8*x**4:1-Math.pow(-2*x+2,4)/2}, ein=x=>Math.pow(clamp(x),3);
export const expo=x=>x>=1?1:x<=0?0:1-Math.pow(2,-10*x);
export const rnd=s=>{let x=Math.sin(s*127.1+311.7)*43758.5453;return x-Math.floor(x)};
export const canvas=document.getElementById('c');
export const R=new T.WebGLRenderer({canvas,antialias:false,preserveDrawingBuffer:true,powerPreference:'high-performance'});
R.setPixelRatio(1);canvas.width=RW;canvas.height=RH;R.setSize(RW,RH,false);R.autoClear=true;R.toneMapping=T.NoToneMapping;R.outputColorSpace=T.LinearSRGBColorSpace;
R.shadowMap.enabled=true;R.shadowMap.type=T.PCFShadowMap;
const rt=(w,h,o={})=>new T.WebGLRenderTarget(w,h,{type:T.HalfFloatType,minFilter:T.LinearFilter,magFilter:T.LinearFilter,depthBuffer:false,...o});
const main=rt(RW,RH,{depthBuffer:true,samples:4}), plain=rt(RW,RH,{depthBuffer:true}), acc=rt(RW,RH,{type:T.FloatType});
const lv=[];for(let i=0;i<7;i++){const w=RW>>(i+1),h=RH>>(i+1);lv.push([rt(w,h),rt(w,h)])}
const qc=new T.OrthographicCamera(-1,1,1,-1,0,1),qg=new T.PlaneGeometry(2,2),qm=new T.Mesh(qg),qs=new T.Scene();qs.add(qm);
export const VS='varying vec2 vUv;void main(){vUv=uv;gl_Position=vec4(position.xy,0.,1.);}';
export const fsq=(mat,target)=>{qm.material=mat;const ac=R.autoClear;R.autoClear=false;R.setRenderTarget(target);R.render(qs,qc);R.autoClear=ac};
const sh=(fs,u,x={})=>new T.ShaderMaterial({uniforms:u,vertexShader:VS,fragmentShader:'varying vec2 vUv;\n'+fs,depthTest:false,depthWrite:false,toneMapped:false,...x});
const addM=sh('uniform sampler2D a;uniform float k;void main(){gl_FragColor=vec4(min(texture2D(a,vUv).rgb,vec3(200.))*k,1.);}',{a:{value:null},k:{value:1}},{blending:T.CustomBlending,blendSrc:T.OneFactor,blendDst:T.OneFactor,blendEquation:T.AddEquation});
const downM=sh(`uniform sampler2D a;uniform vec2 p;uniform float first;vec3 g(vec2 o){vec3 c=texture2D(a,vUv+o*p).rgb;if(first>.5){float l=max(c.r,max(c.g,c.b));c*=1./(1.+l*.06);}return c;}
void main(){vec3 c=g(vec2(0))*4.+g(vec2(1,1))+g(vec2(-1,1))+g(vec2(1,-1))+g(vec2(-1,-1))+2.*(g(vec2(2,0))+g(vec2(-2,0))+g(vec2(0,2))+g(vec2(0,-2)));gl_FragColor=vec4(c/16.,1.);}`,{a:{value:null},p:{value:new T.Vector2()},first:{value:0}});
const upM=sh(`uniform sampler2D a,b;uniform vec2 p;uniform float r;void main(){vec3 c=vec3(0);for(int i=-1;i<=1;i++)for(int j=-1;j<=1;j++){float w=(i==0?2.:1.)*(j==0?2.:1.);c+=w*texture2D(a,vUv+vec2(i,j)*p*1.2).rgb;}gl_FragColor=vec4(mix(texture2D(b,vUv).rgb,c/16.,r),1.);}`,{a:{value:null},b:{value:null},p:{value:new T.Vector2()},r:{value:.6}});
const finM=sh(`uniform sampler2D a,bl,tx;uniform float scrim,bloom,expo,seed,vig,sat,flash,fade,con,grain,dim;uniform vec3 tintS,tintH,flashC;
vec3 aces(vec3 v){v=mat3(.59719,.076,.0284,.35458,.90834,.13383,.04823,.01566,.83777)*v;vec3 a=v*(v+.0245786)-.000090537,b=v*(.983729*v+.432951)+.238081;return clamp(mat3(1.60475,-.10208,-.00327,-.53108,1.10813,-.07276,-.07367,-.00605,1.07602)*(a/b),0.,1.);}
float h(vec2 p){vec3 q=fract(vec3(p.xyx)*.1031);q+=dot(q,q.yzx+33.33);return fract((q.x+q.y)*q.z);}
void main(){vec2 d=vUv-.5;vec3 c=mix(texture2D(a,vUv).rgb,texture2D(bl,vUv).rgb,bloom);c*=expo*(1.-vig*dot(d,d)*1.6);c*=1.-scrim*(1.-smoothstep(.14,.70,vUv.x))*(1.-smoothstep(.12,.74,vUv.y));c+=flashC*flash;c=aces(c*1.6);c=pow(c,vec3(1./2.2));
float l=dot(c,vec3(.2126,.7152,.0722));c=mix(vec3(l),c,sat);c=mix(c,c*c*(3.-2.*c),con);c+=tintS*(1.-l)*(1.-l)*.06+tintH*l*l*.05;c*=1.-dim;
vec4 x=texture2D(tx,vUv);c=c*(1.-x.a)+x.rgb;
float g=h(gl_FragCoord.xy+seed*vec2(37.7,91.3))+h(gl_FragCoord.xy*1.01+seed*vec2(11.7,51.3))-1.;c+=g*grain*(.35+.65*(1.-l));c*=1.-fade;gl_FragColor=vec4(c,1.);}`,
{a:{value:null},bl:{value:null},tx:{value:null},scrim:{value:0},bloom:{value:.08},expo:{value:1},seed:{value:0},vig:{value:.5},sat:{value:1.05},flash:{value:0},flashC:{value:new T.Color(1,1,1)},fade:{value:0},con:{value:.25},grain:{value:.035},dim:{value:0},tintS:{value:new T.Color(0,.15,.4)},tintH:{value:new T.Color(.4,.2,0)}});
export const post=finM.uniforms;
const tc=document.createElement('canvas');tc.width=W;tc.height=H;export const X=tc.getContext('2d');
const tt=new T.CanvasTexture(tc);tt.premultiplyAlpha=true;tt.generateMipmaps=false;tt.minFilter=T.LinearFilter;tt.colorSpace=T.NoColorSpace;post.tx.value=tt;
const defaults={scrim:0,bloom:.08,expo:1,vig:.5,sat:1.05,flash:0,fade:0,con:.25,grain:.035,dim:0};
export function drawFrame(scenes,f,opt={}){
  const t=f/FPS+1e-4;const sc=scenes.find(s=>t>=s.a&&t<s.b)||scenes[scenes.length-1];
  for(const k in defaults)post[k].value=defaults[k];post.flashC.value.set(1,1,1);post.tintS.value.setRGB(0,.15,.4);post.tintH.value.setRGB(.4,.2,0);
  const N=opt.N||FORCE||(typeof sc.N=='function'?sc.N(t-sc.a):sc.N)||4,sh=sc.shutter??.5;
  R.setRenderTarget(acc);R.setClearColor(0,1);R.clear();
  for(let i=0;i<N;i++){const o=(i+.5)/N;const ts=Math.min(sc.b-1e-4,Math.max(sc.a,t+(o-.5)*sh/FPS));
    const j=[((i*.7548776662+.5)%1)-.5,((i*.5698402910+.5)%1)-.5];
    const tg=sc.raw?plain:main;
    sc.render(ts-sc.a,tg,j,ts,i);
    addM.uniforms.a.value=tg.texture;addM.uniforms.k.value=1/N;fsq(addM,acc)}
  if(sc.post)sc.post(t-sc.a,post,t);
  let src=acc;for(let i=0;i<7;i++){downM.uniforms.a.value=src.texture;downM.uniforms.p.value.set(1/src.width,1/src.height);downM.uniforms.first.value=i==0?1:0;fsq(downM,lv[i][0]);src=lv[i][0]}
  let up=lv[6][0];for(let i=5;i>=0;i--){upM.uniforms.a.value=up.texture;upM.uniforms.b.value=lv[i][0].texture;upM.uniforms.p.value.set(1/up.width,1/up.height);upM.uniforms.r.value=.62;fsq(upM,lv[i][1]);up=lv[i][1]}
  X.setTransform(1,0,0,1,0,0);X.globalAlpha=1;X.clearRect(0,0,W,H);if(sc.text&&!opt.notext)sc.text(t-sc.a,X,t);tt.needsUpdate=true;
  post.a.value=acc.texture;post.bl.value=up.texture;post.seed.value=f%977;fsq(finM,null);
}
// ---------- text ----------
const F={cn:'"NSC"',en:'"Mont"'};
export function font(w,s,l='cn'){return `${w} ${s}px ${l=='en'?'"Mont","NSL","NSC"':'"NSL","NSC"'}`}
// masked reveal: chars rise from a clipped baseline
export function line(X,s,x,y,o={}){const{size=80,w=900,l='cn',al='left',col='#fff',sp=0,in:pi=1,out=0,a=1,st=.35,shadow=.55}=o;
  if(pi<=0||out>=1)return 0;X.save();X.font=font(w,size,l);X.textBaseline='alphabetic';const cs=[...s];const ws=cs.map((c,i)=>X.measureText(c).width+sp);
  // use kerning-aware positions
  const pos=cs.map((c,i)=>X.measureText(cs.slice(0,i).join('')).width+sp*i);const tw=X.measureText(s).width+sp*(cs.length-1);
  let x0=al=='center'?x-tw/2:al=='right'?x-tw:x;
  X.fillStyle=col;
  cs.forEach((c,i)=>{const d=cs.length>1?i/(cs.length-1)*st:0;const p=expo(clamp((pi-d)/(1-st)));const q=clamp((out-d*.5)/(1-st*.5));if(p<=0||q>=1)return;
    const dy=(1-p)*size*.55-ein(q)*size*.4;X.globalAlpha=a*clamp(p*1.6)*(1-q);
    if(shadow){X.shadowColor=`rgba(0,0,0,${shadow})`;X.shadowBlur=size*.28;X.shadowOffsetY=size*.03}
    X.fillText(c,x0+pos[i],y+dy)});
  X.restore();return tw}
export const io=(t,a,b,di=.7,do_=.3)=>({in:clamp((t-a)/di),out:clamp((t-(b-do_))/do_)});
// ---------- textures ----------
const tl=new T.TextureLoader();export const tex=(u,srgb=true,rep=false)=>new Promise(r=>tl.load('tex/'+u,t=>{t.colorSpace=srgb?T.SRGBColorSpace:T.NoColorSpace;t.anisotropy=8;t.wrapS=T.RepeatWrapping;if(rep)t.wrapT=T.RepeatWrapping;R.initTexture(t);r(t)}));
export async function fonts(){const L=[['NSL','noto-sans-sc-latin',[500,700,900]],['NSC','noto-sans-sc-chinese-simplified',[500,700,900]],['Mont','montserrat-latin',[500,600,700,800]]];for(const[n,f,ws]of L)for(const w of ws){const ff=new FontFace(n,`url(fonts/${f}-${w}-normal.woff2)`,{weight:w});await ff.load();document.fonts.add(ff)}}
export const NOISE=`float hs(vec3 p){p=fract(p*.3183099+.1);p*=17.;return fract(p.x*p.y*p.z*(p.x+p.y+p.z));}
float ns(vec3 x){vec3 i=floor(x),f=fract(x);f=f*f*(3.-2.*f);return mix(mix(mix(hs(i),hs(i+vec3(1,0,0)),f.x),mix(hs(i+vec3(0,1,0)),hs(i+vec3(1,1,0)),f.x),f.y),mix(mix(hs(i+vec3(0,0,1)),hs(i+vec3(1,0,1)),f.x),mix(hs(i+vec3(0,1,1)),hs(i+vec3(1,1,1)),f.x),f.y),f.z);}
float fbm(vec3 p){float a=.5,s=0.;for(int i=0;i<4;i++){s+=a*ns(p);p=p*2.03+7.1;a*=.5;}return s;}`;
export {T,sh};
