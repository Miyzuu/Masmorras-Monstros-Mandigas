exec(open('resolve.py',encoding='utf-8').read())
from math import sin,cos,radians
def base(x,y):
    x=np.array(x,float);x/=np.linalg.norm(x);y=np.array(y,float);y-=x*y.dot(x);y/=np.linalg.norm(y);return np.vstack([x,y,np.cross(x,y)])
def so_dedo(l,d,a,idx):
    pai=np.eye(4);G={}
    for k in range(3):
        n=f'{d}_{k+1}_{l}'; pai=pai@loc(n)@rot((1,0,0),-a[k]); G[n]=pai@ibm[nj.index(n)]
    ib=ibm[nj.index('mao_'+l)]; out={}
    for k,i in idx.items():
        h=np.c_[P[i],np.ones(len(i))]; o=np.zeros((len(i),3))
        for q in range(4):
            for j in np.unique(JJ[i,q]):
                s=JJ[i,q]==j; o[s]+=W[i][s,q:q+1]*((h[s]@G.get(nj[j],ib).T)[:,:3])
        out[k]=o
    return out
V,F_=arma(['Carabina','Alavanca'],['madeira','aco'])
gat=np.array([0.004,-.016,-.050])
best=[]
GP[:]=[(-80,41,10),(-60,61,10)]
for p in (2,):
  for yw in (4,):
    for zc in (.052,):
      for yc in (-.034,-.040):
        Rm=base((-.08,-cos(radians(p)),sin(radians(p))),(-sin(radians(yw)),-sin(radians(p)),-cos(radians(p))))
        H,pz=palma('R',Rm,((0,yc,zc),(0,.068)),V,F_)
        v=V@H[0].T+H[1]; t=BVHTree.FromPolygons(v.tolist(),F_.tolist()); g=H[0]@gat+H[1]
        _,dono,lado=mao('R',{x:[0,0,0,0] for x in DED}); tot=0; sol={}
        for d in DED[1:]:
            idx={k:np.where(lado&(dono==f'{d}_{k}_R'))[0][::5] for k in(1,2,3)}; m=None
            grade=itertools.product(range(0,46,9),range(0,71,10),(5,20,35)) if d=='indicador' else itertools.product(range(25,91,9),range(35,101,11),(20,40,60))
            for a in grade:
                q=so_dedo('R',d,a,idx); s=[min(sinal(t,x,.05) for x in q[k]) for k in(1,2,3)]
                c=sum(-x*6000 if x<-.0015 else 0 for x in s)
                if d=='indicador': c+=1000*np.linalg.norm(q[3].mean(0)-g)*.8
                else: c+=sum(min(abs(x),.03)*1000*w for x,w in zip(s,(.3,.8,1)))
                if m is None or c<m[0]: m=(c,a,[round(x*1000,1) for x in s])
            tot+=m[0]; sol[d]=m
        best.append((tot,(p,yw,zc,yc),pz,sol,H,t,Rm))
best.sort(key=lambda r:r[0])
for b in best[:3]:
    tot,cs,pz,sol,H,t,Rm=b; ang={d:list(sol[d][1])+[0] if d!='polegar' else 0 for d in DED[1:]}; ang['polegar']=[0,0,0,0]
    m,dono,lado=mao('R',ang); print('PEGA %.0f'%tot,cs,'palma %.4f'%pz,sol,'POL',polegar('R',ang,t,m,dono,lado),'X',Rm[0].round(3),'Y',Rm[1].round(3))
