import {T,sh,fsq,NOISE,tex,W,H,RW,RH,R} from '../engine.js';
const D=Math.PI/180;
export const ll=(la,lo)=>new T.Vector3(Math.cos(la*D)*Math.cos(lo*D),Math.sin(la*D),-Math.cos(la*D)*Math.sin(lo*D));
export const sunAt=(utcH,dec=-23.436)=>ll(dec,(12-utcH)*15); // eq. of time ignored (<0.5deg)
let M;
export async function initEarth(){const[n,d,c,s]=[await tex('8k_earth_nightmap.jpg'),await tex('8k_earth_daymap.jpg'),await tex('8k_earth_clouds.jpg',false),await tex('8k_stars_milky_way.jpg')];
M=sh(NOISE+`uniform sampler2D nt,dt,ct,st;uniform vec3 co,cx,cy,cz,sun;uniform float fl,night,sunI,starI,cr,lightI,t;uniform vec2 jit;
const float Rg=1.,Ra=1.0157;const vec3 bR=vec3(5.8,13.5,33.1)*6.371;const float bM=21.*.9;const float HR=.00125*1.,HM=.00019*1.4;
vec2 rs(vec3 o,vec3 d,float r){float b=dot(o,d),c=dot(o,o)-r*r,h=b*b-c;if(h<0.)return vec2(1e9,-1e9);h=sqrt(h);return vec2(-b-h,-b+h);}
vec2 uvOf(vec3 p){return vec2(atan(-p.z,p.x)/6.2831853+.5,asin(clamp(p.y,-1.,1.))/3.14159265+.5);}
vec4 smp(sampler2D s,vec3 p,float lod,float off){vec2 u=uvOf(p);u.x+=off;return textureLod(s,u,lod);}
// chapman-ish optical depth to space along sun ray
vec2 od(vec3 p,vec3 l){vec2 h=rs(p,l,Ra);float ds=h.y/5.;vec2 o=vec2(0);for(int i=0;i<5;i++){vec3 q=p+l*ds*(float(i)+.5);float a=max(length(q)-Rg,0.);o+=exp(-a/vec2(HR,HM))*ds;}return o;}
void main(){vec2 p=((gl_FragCoord.xy+jit)/vec2(${RW}.,${RH}.)-.5)*vec2(${(W/H).toFixed(5)},1.)*2.;vec3 d=normalize(cx*p.x+cy*p.y+cz*fl);
vec3 o=co;vec2 a=rs(o,d,Ra),g=rs(o,d,Rg);bool hit=g.x>0.&&g.x<1e8;vec3 col=vec3(0);
if(!hit){vec3 e=d;vec2 u=vec2(atan(e.z,e.x)/6.2831853+.5,asin(e.y)/3.14159+.5);vec3 s=textureLod(st,u,0.).rgb;col=s*s*starI;
 float m=dot(d,sun);col+=sunI*(vec3(1.,.93,.82)*(smoothstep(.99994,.99997,m)*900.+pow(max(m,0.),9000.)*16.)+sunI*vec3(1.,.70,.40)*(pow(max(m,0.),1400.)*1.1+pow(max(m,0.),160.)*.16+pow(max(m,0.),24.)*.035));}
else{vec3 P=o+d*g.x,N=normalize(P);float nd=dot(N,sun);float px=g.x/fl*2./${RH}./max(.12,dot(-d,N));float lod=max(0.,log2(px*8192./6.2831)-.35);
 vec3 dy=smp(dt,N,lod,0.).rgb;vec3 nn=smp(nt,N,lod,0.).rgb;float cl=smp(ct,N,lod,cr).r;float cs=smp(ct,normalize(N+sun*.004),lod,cr).r;
 float day=smoothstep(-.06,.25,nd);vec3 tr=exp(-(bR*od(N*1.0002,sun).x+bM*od(N*1.0002,sun).y));
 float oc=smoothstep(.02,.10,dy.b-dy.r*.9)*(1.-smoothstep(.12,.3,dy.r));
 vec3 hf=normalize(sun-d);float sp=pow(max(dot(N,hf),0.),90.)*oc*.55+pow(max(dot(N,hf),0.),14.)*oc*.05;
 vec3 base=pow(dy,vec3(1.18))*1.05;vec3 L=tr*max(nd,0.)*3.2;col=base*L*(1.-.55*cs)+sp*tr*5.*step(0.,nd)*(1.-cl);
 col=mix(col,vec3(.95)*L*(.6+.4*(cl-cs*.4+.4)),smoothstep(.12,.95,cl)*.92);
 // city lights
 float x0=max(nn.r*.7+nn.g*.45-nn.b*.22-.012,0.);float g1=ns(N*2600.),g2=ns(N*7300.),g3=ns(N*17000.);float nr=1.-smoothstep(0.,.9,lod);float gr=mix(g1*.6+g2*.6,g1*.25+pow(g2,2.)*.8+pow(g3,3.)*1.9*step(.0,1.),nr);float li=pow(x0,1.15)*1.5*mix(1.,gr*gr*2.2,.8*(1.-smoothstep(0.,2.5,lod)))+nr*pow(g3,9.)*smoothstep(.004,.05,x0)*1.3;
 vec3 lc=mix(vec3(1.,.52,.20),vec3(1.,.84,.62),smoothstep(.05,1.1,li));
 float nm=1.-smoothstep(-.16,.02,nd);col+=lc*li*lightI*nm*(1.-.72*smoothstep(.1,.7,cl));
 col+=nm*night*(vec3(.020,.032,.062)*(dy*1.6+.12)+vec3(.030,.040,.062)*cl);}
 // atmosphere
if(a.y>0.){float t0=max(a.x,0.),t1=hit?g.x:a.y;const int NS=18;float ds=(t1-t0)/float(NS);vec2 ov=vec2(0);vec3 sR=vec3(0),sM=vec3(0);float ag=0.;
 for(int i=0;i<NS;i++){float x=(float(i)+.5)/float(NS);vec3 q=o+d*(t0+(t1-t0)*x);float r=length(q),h=max(r-Rg,0.);vec2 dn=exp(-h/vec2(HR,HM))*ds;ov+=dn;
  float b=dot(q,sun),pp=length(q-sun*b);float sd=b>0.?1.:smoothstep(Rg-.0004,Rg+.0022,pp);
  if(sd>0.){vec2 ol=od(q,sun);vec3 T=exp(-bR*(ol.x+ov.x)*1.-bM*(ol.y+ov.y));sR+=T*dn.x*sd;sM+=T*dn.y*sd;}
  float k=(h-.0142)/.0011;ag+=exp(-k*k)*ds;}
 float m=dot(d,sun);float pr=.0597*(1.+m*m),gg=.76;float pm=.1193*(1.-gg*gg)*(1.+m*m)/((2.+gg*gg)*pow(1.+gg*gg-2.*gg*m,1.5));
 col=col*exp(-bR*ov.x-bM*ov.y)+12.*(sR*bR*pr*1.+sM*bM*pm*1.);col+=ag*vec3(.10,.42,.20)*night*.55;}
gl_FragColor=vec4(col,1.);}`,{nt:{value:n},dt:{value:d},ct:{value:c},st:{value:s},co:{value:new T.Vector3()},cx:{value:new T.Vector3()},cy:{value:new T.Vector3()},cz:{value:new T.Vector3()},sun:{value:new T.Vector3(1,0,0)},fl:{value:2.4},night:{value:1},sunI:{value:1},starI:{value:.35},cr:{value:0},lightI:{value:2.2},t:{value:0},jit:{value:new T.Vector2()}});}
// cam: pos Vector3, tgt Vector3, up Vector3
export function earth(tg,j,{pos,tgt,up,fov=40,sun,...u}){const U=M.uniforms;U.co.value.copy(pos);const z=tgt.clone().sub(pos).normalize(),x=z.clone().cross(up).normalize(),y=x.clone().cross(z);U.cx.value.copy(x);U.cy.value.copy(y);U.cz.value.copy(z);U.fl.value=1/Math.tan(fov*D/2);U.sun.value.copy(sun);U.jit.value.set(j[0],j[1]);
 const d={night:1,sunI:1,starI:.35,cr:0,lightI:2.2};for(const k in d)U[k].value=u[k]??d[k];fsq(M,tg)}
