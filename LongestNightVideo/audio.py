import numpy as np,soundfile as sf,scipy.signal as s
sr=48000;A0=119.93;B=60/103.31;D=131.543-A0;BAR=4*B
x,_=sf.read('ref.wav');n0=int(A0*sr);T=23.87*BAR+D;N=int(T*sr);m=x[n0:n0+N].copy()
if len(m)<N:m=np.vstack([m,np.zeros((N-len(m),2))])
t=np.arange(N)/sr
m*=np.clip(t/.06,0,1)[:,None]
rng=np.random.default_rng(3);fx=np.zeros((N,2))
def put(sig,at,g=1,pan=0):
  i=int(at*sr);sig=np.asarray(sig);
  if i<0:sig=sig[-i:];i=0
  k=min(len(sig),N-i);fx[i:i+k,0]+=sig[:k]*g*(1-max(0,pan));fx[i:i+k,1]+=sig[:k]*g*(1+min(0,pan))
def bp(z,a,b,o=2):return s.sosfilt(s.butter(o,[a,b],'band',fs=sr,output='sos'),z)
def lp(z,a,o=2):return s.sosfilt(s.butter(o,a,'low',fs=sr,output='sos'),z)
def noise(d):return rng.standard_normal(int(d*sr))
b=lambda k:D+k*B
# tension bed in the silent bar: low hiss swelling
d=4*B;z=noise(d);u=np.linspace(0,1,len(z));put(lp(z,220,3)*u**2*.9+bp(z,1500,6000)*u**3*.10,b(-4),.55)
for k in(-3,-2,-1): # countdown ticks: soft low knock
  q=np.arange(int(.35*sr))/sr;put(np.sin(2*np.pi*(62*q+18*(1-np.exp(-q*30))/30*3))*np.exp(-q*13)+bp(noise(.35),1800,5200)*np.exp(-q*120)*.35,b(k),.34)
# ignition roar
d=9*B;z=noise(d);q=np.arange(len(z))/sr;env=np.minimum(1,q/.03)*np.exp(-q*.42)*(1+.25*np.sin(2*np.pi*11*q)*np.exp(-q));r=lp(z,130,4)*2.4+bp(z,130,700)*.35;put(r*env,b(0),.30)
q=np.arange(int(1.6*sr))/sr;put(np.sin(2*np.pi*(34*q+30*(1-np.exp(-q*9))/9))*np.exp(-q*2.6),b(0),.42)
# puzzle clicks on half beats, final snap
def click(g=1,f=1700):q=np.arange(int(.09*sr))/sr;return (bp(noise(.09),f*.6,f*1.8)*np.exp(-q*85)+.4*np.sin(2*np.pi*f*.32*q)*np.exp(-q*70))*g
for k in range(11):put(click(1,1500+rng.random()*700),b(8)+(.5+k*.5)*B,.13,rng.random()*.8-.4)
put(click(1.5,1300),b(8)+6*B,.26)
# whooshes into cuts
def wh(d,a=300,c=3000):z=noise(d);u=np.linspace(0,1,len(z));return bp(z,a,c)*u**3
for k in(4,16,24,32,40,64,80):put(wh(B*1.0),b(k)-B*1.0,.09)
# catch thumps
for k in(24+4,80+4):
  q=np.arange(int(1.1*sr))/sr;put(np.sin(2*np.pi*(44*q+14*(1-np.exp(-q*16))/16))*np.exp(-q*4.2)+lp(noise(1.1),900)*np.exp(-q*18)*.4,b(k),.36)
# descent rumble under catches
for k0,k1 in((24,28),(80,84)):
  d=(k1-k0)*B+.5;z=noise(d);q=np.arange(len(z))/sr;put(lp(z,160,3)*1.4*np.minimum(1,q/.4)*np.clip((d-q)/.5,0,1),b(k0),.12)
# truck drive-off
d=4*B;z=noise(d);q=np.arange(len(z))/sr;ph=np.cumsum(90+230*(q/d)**1.6)/sr*2*np.pi;put((np.sin(ph)*.5+np.sin(2*ph)*.25)*np.clip(q/.4,0,1)*np.clip((d-q)/.2,0,1)*.5+bp(z,500,2500)*.2*(q/d)**2,b(44),.05)
mix=m*.94+fx*.62
# tail fade
f=np.clip((T-t)/1.6,0,1)**1.3;mix*=f[:,None]
import pyloudnorm as pl
me=pl.Meter(sr);L=me.integrated_loudness(mix);print('lufs',L,'peak',np.abs(mix).max())
mix*=10**((-13.0-L)/20)
# soft look-ahead limiter
pk=np.abs(mix).max(1);w=int(.004*sr);from scipy.ndimage import maximum_filter1d,uniform_filter1d
g=np.minimum(1,.84/np.maximum(maximum_filter1d(pk,2*w+1),1e-6));g=uniform_filter1d(g,w);mix*=g[:,None]
print('out lufs',me.integrated_loudness(mix),'peak',np.abs(mix).max(),'dur',N/sr,'min gain',g.min());sf.write('mix.wav',mix,sr,subtype='PCM_24')
