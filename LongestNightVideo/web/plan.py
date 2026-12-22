import math,sys
B=60/103.31;BAR=4*B;D=131.543-119.93
S=[('night',-5.02,-1,'x'),('engine',-1,1,'launch'),('launch',1,1.625,'launch'),('launch2',1.625,2,'launch'),('puzzle',2,4,'puzzle'),('chip',4,6,'chip'),('catch',6,8,'launch'),('vault',8,10,'vault'),('truck',10,12,'truck'),('mont',12,14,'launch,puzzle,chip,vault,truck,orbit'),('orbit',14,16,'orbit'),('solar',16,18,'solar'),('sunrise',18,20,'x'),('ship',20,22.25,'launch'),('morning',22.25,23.87,'x')]
f=lambda b:max(0,math.ceil((D+b*BAR-1e-4)*30))
def segs(ch=10**9):
  o=[]
  for n,a,b,m in S:
    x,y=f(a),f(b);k=max(1,math.ceil((y-x)/ch));
    for i in range(k): o.append((f'{n}_{i:02d}',x+(y-x)*i//k,x+(y-x)*(i+1)//k,m))
  return o
if __name__=='__main__':
  for s in segs(int(sys.argv[1]) if len(sys.argv)>1 else 10**9): print(*s)
