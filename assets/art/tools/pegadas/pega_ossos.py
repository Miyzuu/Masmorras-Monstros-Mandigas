# Fecha cada dedo até encostar na arma, com a malha e o esqueleto de verdade do Lampião.
import sys,json,struct,numpy as np
from mathutils.bvhtree import BVHTree
from mathutils import Vector
def glb(p):
    b=open(p,'rb').read(); n=struct.unpack('<I',b[12:16])[0]; return json.loads(b[20:20+n]),b[28+n:]
def acc(J,B,i):
    a=J['accessors'][i]; v=J['bufferViews'][a['bufferView']]; t={5126:'<f4',5123:'<u2',5125:'<u4',5121:'u1'}[a['componentType']]; k={'SCALAR':1,'VEC2':2,'VEC3':3,'VEC4':4,'MAT4':16}[a['type']]
    o=v.get('byteOffset',0)+a.get('byteOffset',0); return np.frombuffer(B,t,a['count']*k,o).reshape(-1,k)
J,B=glb('modelos/lampiao-v18.glb'); N=J['nodes']; nome={x['name']:i for i,x in enumerate(N)}
def q2m(q): x,y,z,w=q; return np.array([[1-2*(y*y+z*z),2*(x*y-z*w),2*(x*z+y*w)],[2*(x*y+z*w),1-2*(x*x+z*z),2*(y*z-x*w)],[2*(x*z-y*w),2*(y*z+x*w),1-2*(x*x+y*y)]])
def loc(n):
    x=N[nome[n]]; m=np.eye(4); m[:3,:3]=q2m(x.get('rotation',[0,0,0,1])); m[:3,3]=x.get('translation',[0,0,0]); return m
def rot(e,g):
    e=np.array(e,float); e/=np.linalg.norm(e); a=np.radians(g); K=np.array([[0,-e[2],e[1]],[e[2],0,-e[0]],[-e[1],e[0],0]]); m=np.eye(4); m[:3,:3]=np.eye(3)+np.sin(a)*K+(1-np.cos(a))*K@K; return m
me=[m for m in J['meshes'] if m['name']=='Maos'][0]; sk=J['skins'][0]; nj=[N[i]['name'] for i in sk['joints']]; ibm=acc(J,B,sk['inverseBindMatrices']).reshape(-1,4,4).transpose(0,2,1)
P=[];JJ=[];W=[];F=[];o=0
for pr in me['primitives']:
    a=pr['attributes']; p=acc(J,B,a['POSITION']); P.append(p); JJ.append(acc(J,B,a['JOINTS_0'])); w=acc(J,B,a['WEIGHTS_0']).astype(float); W.append(w/w.sum(1,keepdims=True)); F.append(acc(J,B,pr['indices']).reshape(-1,3)+o); o+=len(p)
P=np.vstack(P);JJ=np.vstack(JJ).astype(int);W=np.vstack(W);F=np.vstack(F)
DED=['polegar','indicador','medio','anelar','minimo']
def mao(l,ang):
    """vértices da mão no espaço do osso mao_l. ang[dedo]=[a1,a2,a3] ou polegar [oposição,a2,a3]; 4o valor = abre para o lado"""
    fora=-1 if l=='R' else 1; G={'mao_'+l:np.eye(4)}
    for d in DED:
        a=ang[d]; pai=np.eye(4)
        for k in range(3):
            n=f'{d}_{k+1}_{l}'
            if d=='polegar': R=rot((-.3,fora*.65,-fora*.7),a[0])@rot((1,0,0),-a[1]) if k==0 else rot((1,0,0),-a[k+1])
            else:
                R=rot((1,0,0),-a[k])
                if k==0 and len(a)>3: R=rot((0,0,1),a[3])@R
            pai=pai@loc(n)@R; G[n]=pai
    M={n:G[n]@ibm[nj.index(n)] for n in G}
    ib=ibm[nj.index('mao_'+l)]
    h=np.c_[P,np.ones(len(P))]; out=np.zeros((len(P),3)); dono=np.array([nj[JJ[i,np.argmax(W[i])]] for i in range(len(P))])
    for k in range(4):
        for j in np.unique(JJ[:,k]):
            s=JJ[:,k]==j; m=M.get(nj[j],ib if not nj[j].endswith('_'+l) or nj[j].startswith(('ante','solto','braco')) else None)
            if m is None: m=ib
            out[s]+=(W[s,k:k+1])*((h[s]@m.T)[:,:3])
    lado=P[:,0]<0 if l=='R' else P[:,0]>0
    return out,dono,lado
if __name__=='__main__':
    v,d,l=mao('R',{x:[0,0,0] for x in DED}); v=v[l]
    print('CAIXA',v.min(0).round(3),v.max(0).round(3)); 
    for x in ['mao_R','indicador_1_R','indicador_2_R','indicador_3_R','medio_3_R','minimo_3_R','polegar_1_R','polegar_3_R']:
        s=(d[l]==x); print('PARTE',x,v[s].min(0).round(3),v[s].max(0).round(3))
