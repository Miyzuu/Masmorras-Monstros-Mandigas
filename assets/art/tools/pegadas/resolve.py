import sys; sys.path.insert(0,'.')
exec(open('pega_ossos.py',encoding='utf-8').read().split("if __name__")[0])
JA,BA=glb('modelos/armas.glb')
def arma(nomes,so=None,ate=None):
    V=[];F_=[];o=0
    for n in JA['nodes']:
        if n['name'] not in nomes: continue
        t=np.array(n.get('translation',[0,0,0]))
        for p in JA['meshes'][n['mesh']]['primitives']:
            mt=JA['materials'][p['material']]['name']
            if so and mt not in so: continue
            v=acc(JA,BA,p['attributes']['POSITION'])+t; V.append(v); F_.append(acc(JA,BA,p['indices']).reshape(-1,3)+o); o+=len(v)
    return np.vstack(V),np.vstack(F_)
def sinal(t,p,lim=.06):
    r=t.find_nearest(Vector(p),lim)
    if r[0] is None: return lim
    d=Vector(p)-r[0]; return r[3] if d.dot(r[1])>=0 else -r[3]
LIM={'polegar':[60,55,70],'indicador':[88,100,68],'medio':[90,102,70],'anelar':[90,102,70],'minimo':[90,102,70]}
PASSO={'polegar':[1.2,1.0,1.0],'indicador':[1.0,1.15,.7],'medio':[1.0,1.15,.7],'anelar':[1.0,1.15,.7],'minimo':[1.0,1.15,.7]}
def fecha(l,H,V,F_,ini={},folga=.0008,fixos={}):
    """H: arma no espaço da mão (R,t)"""
    v=V@H[0].T+H[1]; t=BVHTree.FromPolygons(v.tolist(),F_.tolist())
    ang={d:list(ini.get(d,[0,0,0,0])) for d in DED}; fixos=dict(fixos); fixos.setdefault('polegar',[0,0,0,0]); m,dono,lado=mao(l,ang)
    idx={(d,k):np.where(lado&(dono==f'{d}_{k+1}_{l}'))[0] for d in DED for k in range(3)}
    vivo={d:0 for d in DED if d not in fixos}
    for d in fixos: ang[d]=list(fixos[d])
    for it in range(70):
        if not vivo: break
        novo={d:list(ang[d]) for d in DED}
        for d,k0 in vivo.items():
            for k in range(k0,3): novo[d][k]=min(LIM[d][k],ang[d][k]+1.6*PASSO[d][k])
        m,_,_=mao(l,novo)
        for d in list(vivo):
            toca=-1
            for k in range(3):
                i=idx[d,k][::2]
                if len(i) and min(sinal(t,m[q]) for q in i)<folga: toca=k
            if toca>=0:
                # a falange k encostou: as juntas até ela param
                vivo[d]=max(vivo[d],toca+1)
            else: ang[d]=novo[d]
            if vivo[d]>=3 or all(ang[d][k]>=LIM[d][k]-.1 for k in range(vivo[d],3)): vivo.pop(d)
    m,_,_=mao(l,ang); dist={}
    for d in DED: dist[d]=[round(1000*min([sinal(t,m[q]) for q in idx[d,k]] or [.06]),1) for k in range(3)]
    return ang,dist,t,m,dono,lado
def palma(l,Rm,centro,V,F_,extra=0.):
    """encosta a arma na palma: devolve H com o ponto 'centro' da arma (x,y dados na mão) à menor profundidade sem entrar"""
    m,dono,lado=mao(l,{d:[8,8,5,0] for d in DED}); i=np.where(lado&np.isin(dono,['mao_'+l]))[0]
    lo,hi=.0,.09
    for _ in range(16):
        z=(lo+hi)/2; T=np.array([centro[1][0],centro[1][1],-z])-Rm@np.array(centro[0]); v=V@Rm.T+T; t=BVHTree.FromPolygons(v.tolist(),F_.tolist())
        if min(sinal(t,m[q]) for q in i)<-.0015+extra: lo=z
        else: hi=z
    return (Rm,np.array([centro[1][0],centro[1][1],-hi])-Rm@np.array(centro[0])),hi
def nota(d): return sum(min(abs(x),25) if x>0 else 3*abs(x) for k in d for x in d[k][0 if k!='polegar' else 1:])

import itertools
def polegar(l,ang,t,m0,dono,lado,alvo=1.0):
    """procura a posição do polegar que encosta na arma ou por cima dos dedos, sem entrar em nada"""
    ded=lado&~np.char.startswith(dono.astype(str),'polegar')
    # malha dos outros dedos
    f=F[np.all(ded[F],1)]; td=BVHTree.FromPolygons(m0.tolist(),f.tolist())
    i={k:np.where(lado&(dono==f'polegar_{k}_{l}'))[0][::3] for k in(1,2,3)}
    melhor=None
    for a in itertools.product(range(*GP[0]),range(*GP[1]),(-10,0,15,30,45),(-10,0,20,40,60)):
        m=soh_polegar(l,a,i); c=0
        for k in (2,3):
            s=np.array([min(sinal(t,p,.05),sinal(td,p,.05)) for p in m[k]]); g=s.min()
            c+=(-g*4000 if g<-.0012 else abs(g-.0005)*1000*(1.4 if k==3 else .6))
        s=min(sinal(t,p,.05) for p in m[1]); c+=(-s*2500 if s<-.003 else 0)
        c+=.012*(abs(a[0]-25)+abs(a[1])+abs(a[2]-20)+abs(a[3]-25))
        if melhor is None or c<melhor[0]: melhor=(c,a)
    return melhor
GP=[(-20,71,10),(-30,41,10)]
def soh_polegar(l,a,idx):
    fora=-1 if l=='R' else 1; pai=np.eye(4); G={}
    for k in range(3):
        n=f'polegar_{k+1}_{l}'; R=rot((-.3,fora*.65,-fora*.7),a[0])@rot((1,0,0),-a[1]) if k==0 else rot((1,0,0),-a[k+1])
        pai=pai@loc(n)@R; G[n]=pai@ibm[nj.index(n)]
    ib=ibm[nj.index('mao_'+l)]; out={}
    for k,i in idx.items():
        h=np.c_[P[i],np.ones(len(i))]; o=np.zeros((len(i),3))
        for q in range(4):
            for j in np.unique(JJ[i,q]):
                s=JJ[i,q]==j; o[s]+=W[i][s,q:q+1]*((h[s]@G.get(nj[j],ib).T)[:,:3])
        out[k]=o
    return out
