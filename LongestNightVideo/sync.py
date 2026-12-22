import sys,subprocess,numpy as np,soundfile as sf,scipy.signal as s
raw=subprocess.run(f'ffmpeg -v error -i {sys.argv[1]} -vf scale=96:54,format=gray -f rawvideo -'.split(),capture_output=True).stdout
v=np.frombuffer(raw,np.uint8).reshape(-1,54,96).astype(float);d=np.abs(np.diff(v,axis=0)).mean((1,2))
x,sr=sf.read('mix.wav');x=x.mean(1);h=240
lo=s.sosfiltfilt(s.butter(4,[35,140],'band',fs=sr,output='sos'),x);e=np.sqrt(np.convolve(lo**2,np.ones(480)/480,'same'))[::h];od=np.maximum(0,np.diff(np.log(e+1e-3)))
p,_=s.find_peaks(od,height=.12,distance=30);on=p*h/sr
B=60/103.31;D=131.543-119.93
for n in(-20,-4,0,1,2,4,6.5,8,16,24,32,40,48,49,50,51,52,53,54,56,64,72,80,89):
  t=D+n*B;i=int(round(t*30));w=d[max(0,i-3):i+3];k=max(0,i-3)+w.argmax()+1;a=on[np.abs(on-t).argmin()]
  print(f'beat {n:5} t={t:6.3f} cut@{k/30:6.3f} ({(k/30-t)*1000:+4.0f}ms, diff {w.max():.0f})  kick {(a-t)*1000:+4.0f}ms')
