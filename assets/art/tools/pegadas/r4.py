exec(open('r3.py',encoding='utf-8').read().split("V,F_=arma(")[0])
V,F_=arma(['Carabina','Alavanca'],['madeira','aco'])
Rm=base((-.08,-.996,.035),(-.069,-.029,-.997)); T=np.array([0,.068,-.0419])-Rm@np.array([0,-.034,.052])
v=V@Rm.T+T; t=BVHTree.FromPolygons(v.tolist(),F_.tolist()); _,dono,lado=mao('R',{x:[0,0,0,0] for x in DED})
i={k:np.where(lado&(dono==f'polegar_{k}_R'))[0][::3] for k in(1,2,3)}; r=[]
for a in itertools.product(range(-60,61,10),range(-60,61,10),(-10,5,20,35),(0,20,40)):
    m=soh_polegar('R',a,i); s=[min(sinal(t,p,.05) for p in m[k]) for k in(1,2,3)]; ponta=m[3].mean(0); raiz=m[1].mean(0); d=(ponta-raiz)/np.linalg.norm(ponta-raiz)
    c=sum(-x*4000 if x<-.0015 else 0 for x in s)+min(abs(s[2]),.03)*1000+min(abs(s[1]),.03)*500+25*(1-d[1])+.02*(abs(a[0])+abs(a[1])); r.append((c,a,[round(x*1000,1) for x in s],d.round(2)))
r.sort(key=lambda x:x[0])
for x in r[:3]: print('POL',x)
