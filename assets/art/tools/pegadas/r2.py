exec(open('resolve.py',encoding='utf-8').read())
from math import sin,cos,radians
qual=sys.argv[-1]
def base(x,y):
    x=np.array(x,float);x/=np.linalg.norm(x);y=np.array(y,float);y-=x*y.dot(x);y/=np.linalg.norm(y);return np.vstack([x,y,np.cross(x,y)])
res=[]
if qual=='facao':
    l='R'; V,F_=arma(['Peixeira'],['pano','madeira','latao','aco'])
    casos=[((th,px,py),base((0,-sin(radians(th)),cos(radians(th))),(0,-cos(radians(th)),-sin(radians(th)))),((0,-.001,.004),(px,py))) for th in(14,22,30) for px in(.006,.014) for py in(.052,.060,.068)]
elif qual=='coronha':
    l='R'; V,F_=arma(['Carabina','Alavanca'],['madeira','aco'])
    if not any(n['name']=='Alavanca' for n in JA['nodes']): print('SEM ALAVANCA')
    casos=[((p,yw,zc,yc),base((-.10,-cos(radians(p)),sin(radians(p))),(-sin(radians(yw)),-sin(radians(p)),-cos(radians(p)))),((.0,yc,zc),(.0,.068))) for p in(-8,4) for yw in(0,12,24) for zc in(.054,.062,.070) for yc in(-.030,-.038)]
else:
    l='L'; V,F_=arma(['Carabina'],['madeira','aco'])
    casos=[((g,r,py),base((-cos(radians(g)),sin(radians(r)),-sin(radians(g))),(sin(radians(g)),.0,-cos(radians(g)))),((0,.030,-.262),(.004,py))) for g in(25,40,55) for r in(0,12) for py in(.05,.065,.08)]
for nome_,Rm,c in casos:
    H,pz=palma(l,Rm,c,V,F_); ang,dist,t,m,dono,lado=fecha(l,H,V,F_)
    dd={k:v for k,v in dist.items() if k!='polegar'}; ang['indicador']=ang['indicador']; res.append((nota(dd),nome_,pz,ang,dd,H,Rm,c,t,m,dono,lado))
res.sort(key=lambda r:r[0])
for r in res[:3]:
    n,nm,pz,ang,dd,H,Rm,c,t,m,dono,lado=r; p=polegar(l,ang,t,m,dono,lado)
    print('PEGA',qual,'%.0f'%n,nm,'palma z %.4f'%pz,{k:[round(q) for q in v[:3]] for k,v in ang.items() if k!='polegar'},'POLEGAR',p,dd,'X',Rm[0].round(3),'Y',Rm[1].round(3),'C',c)
