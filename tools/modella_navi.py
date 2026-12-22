#!/usr/bin/env python3
"""Modella le astronavi originali di Orlo Nero e le salva in assets/modelli/*.glb.
Prua verso +X, alto +Y. Lato dell'esagono = 1. Le due navi madri nascono dagli stessi esagoni della mappa."""
import numpy as np, json, struct, os, math
S3=math.sqrt(3); OUT=os.path.join(os.path.dirname(__file__),'..','assets','modelli')
MAT={'scafo':(.55,.5,.43),'scuro':(.09,.1,.12),'accento':(.9,.42,.08),'luce':(1,.75,.4),'corallo':(.62,.74,.68),'vetro':(.25,.9,.75),'motore':(1,.55,.2)}
DIR=[(1,0),(0,1),(-1,1),(-1,0),(0,-1),(1,-1)]
def cen(q,r): return np.array([S3*(q+r/2),0,1.5*r])
class M:
    def __init__(s): s.t={}
    def tri(s,m,a,b,c): s.t.setdefault(m,[]).append((np.array(a,float),np.array(b,float),np.array(c,float)))
    def quad(s,m,a,b,c,d): s.tri(m,a,b,c); s.tri(m,a,c,d)
    def loft(s,m,anelli,chiudi=True):
        """anelli: liste di punti con lo stesso numero di vertici"""
        n=len(anelli[0]); P=[np.array(a,float) for a in anelli]
        c0=sum(p.mean(0) for p in P)/len(P)
        for A,B in zip(P,P[1:]):
            c=(A.mean(0)+B.mean(0))/2
            for i in range(n):
                j=(i+1)%n; s.fuori(m,[A[i],A[j],B[j],B[i]],c)
        if chiudi:
            for A,o in((P[0],P[1]),(P[-1],P[-2])):
                g=A.mean(0)
                for i in range(n): s.fuori(m,[g,A[i],A[(i+1)%n]],o.mean(0))
    def fuori(s,m,p,c):
        nn=np.cross(p[1]-p[0],p[2]-p[0])
        if len(p)==4: nn=nn+np.cross(p[2]-p[0],p[3]-p[0])
        if np.dot(nn,sum(p)/len(p)-c)<0: p=p[::-1]
        s.tri(m,*p[:3])
        if len(p)==4: s.tri(m,p[0],p[2],p[3])
    def fuso(s,m,sez,n=8,rot=0,o=(0,0,0)):
        """sez: (x, raggioY, raggioZ, dy, dz)"""
        s.loft(m,[[(x+o[0],o[1]+dy+ry*math.sin(rot+2*math.pi*i/n),o[2]+dz+rz*math.cos(rot+2*math.pi*i/n)) for i in range(n)] for x,ry,rz,dy,dz in sez])
    def cassa(s,m,c,d,sm=.12):
        """scatola smussata centro c, dimensioni d"""
        c=np.array(c,float); x,y,z=np.array(d,float)/2; k=sm*min(d)
        an=[]
        for px,f in((-x,1),(-x+k,0),(x-k,0),(x,1)):
            a=y-k*f; b=z-k*f
            an.append([c+np.array(v) for v in((px,a-k,b),(px,a,b-k),(px,a,-b+k),(px,a-k,-b),(px,-a+k,-b),(px,-a,-b+k),(px,-a,b-k),(px,-a+k,b))])
        s.loft(m,an)
    def tubo(s,m,pts,rr,n=6):
        pts=[np.array(p,float) for p in pts]; an=[]; up=np.array([0,1,.01])
        for i,p in enumerate(pts):
            t=pts[min(i+1,len(pts)-1)]-pts[max(i-1,0)]; t/=np.linalg.norm(t)
            u=np.cross(up,t); u/=np.linalg.norm(u)+1e-9; v=np.cross(t,u); r=rr[i] if isinstance(rr,(list,tuple)) else rr
            an.append([p+r*(u*math.cos(2*math.pi*k/n)+v*math.sin(2*math.pi*k/n)) for k in range(n)])
        s.loft(m,an)
    def prisma(s,m,c,r,y0,y1,r1=None,sp=.08):
        r1=r1 or r; e=lambda R,y:[(c[0]+R*math.cos(math.pi/6+k*math.pi/3),y,c[2]+R*math.sin(math.pi/6+k*math.pi/3)) for k in range(6)]
        s.loft(m,[e(r-sp,y0),e(r,y0+sp),e(r1,y1-sp),e(r1-sp,y1)])
    def gira(s,ang):
        o=M(); c,n=math.cos(ang),math.sin(ang); R=np.array([[c,0,-n],[0,1,0],[n,0,c]])
        o.t={m:[tuple(R@p for p in t) for t in l] for m,l in s.t.items()}; return o
    def girax(s,ang):
        o=M(); c,n=math.cos(ang),math.sin(ang); R=np.array([[1,0,0],[0,c,-n],[0,n,c]])
        o.t={m:[tuple(R@p for p in t) for t in l] for m,l in s.t.items()}; return o
    def unisci(s,o):
        for m,l in o.t.items(): s.t.setdefault(m,[]).extend(l)
    def salva(s,nome):
        buf=b'';acc=[];bv=[];pr=[];mats=[]
        for m,l in s.t.items():
            P=np.array(l,np.float32).reshape(-1,3); T=P.reshape(-1,3,3)
            N=np.cross(T[:,1]-T[:,0],T[:,2]-T[:,0]); g=np.linalg.norm(N,axis=1)>1e-9; T=T[g];N=N[g]; N/=np.linalg.norm(N,axis=1)[:,None]
            P=T.reshape(-1,3); N=np.repeat(N,3,0).astype(np.float32); a={}
            for k,v in(('POSITION',P),('NORMAL',N)):
                bv.append({'buffer':0,'byteOffset':len(buf),'byteLength':v.nbytes}); buf+=v.astype(np.float32).tobytes()
                d={'bufferView':len(bv)-1,'componentType':5126,'count':len(v),'type':'VEC3'}
                if k=='POSITION': d['min']=v.min(0).tolist();d['max']=v.max(0).tolist()
                acc.append(d);a[k]=len(acc)-1
            mats.append({'name':m,'pbrMetallicRoughness':{'baseColorFactor':[*MAT[m],1],'metallicFactor':.3,'roughnessFactor':.6}})
            pr.append({'attributes':a,'material':len(mats)-1})
        j=json.dumps({'asset':{'version':'2.0'},'scene':0,'scenes':[{'nodes':[0]}],'nodes':[{'mesh':0,'name':nome}],'meshes':[{'name':nome,'primitives':pr}],'materials':mats,'accessors':acc,'bufferViews':bv,'buffers':[{'byteLength':len(buf)}]}).encode()
        j+=b' '*(-len(j)%4)
        open(f'{OUT}/{nome}.glb','wb').write(struct.pack('<4sIII4s',b'glTF',2,28+len(j)+len(buf),len(j),b'JSON')+j+struct.pack('<I4s',len(buf),b'BIN\0')+buf)
        print(nome,sum(map(len,s.t.values())),'triangoli')

# ---------------- LEGA DELL'ORLO: attrezzi da miniera armati. Due travi, cabina decentrata, attrezzo a prua.
def lega(tipo):
    m=M(); largo={'cesello':.36,'maglio':.44,'trivella':.42}[tipo]
    for z in(-largo,largo):                                  # travi laterali a traliccio
        for y in(-.07,.07): m.cassa('scuro',(-.02,y,z),(1.05,.035,.05))
        for i in range(6): m.tubo('scafo',[(-.5+i*.19,-.07,z),(-.41+i*.19,.07,z)],.018,4)
        m.fuso('scafo',[(-.72,.09,.09,0,0),(-.68,.13,.13,0,0),(-.4,.15,.15,0,0),(-.3,.1,.1,0,0)],8,.39,(0,0,z))   # motori a barile
        m.fuso('scuro',[(-.79,.12,.12,0,0),(-.7,.09,.09,0,0)],8,.39,(0,0,z)); m.fuso('motore',[(-.8,.085,.085,0,0),(-.78,.085,.085,0,0)],8,.39,(0,0,z))
        m.cassa('accento',(-.5,.15,z),(.16,.03,.12))
    m.cassa('scafo',(-.22,0,0),(.36,.2,largo*2-.06)); m.cassa('scuro',(-.22,.11,0),(.26,.05,largo*1.3))
    for z in(-.12,0,.12): m.cassa('accento' if z==0 else 'scafo',(-.22,.145,z),(.2,.03,.07))
    m.cassa('scafo',(.24,0,0),(.12,.1,largo*2-.04))
    zc=-largo*.45                                              # cabina decentrata, a lanterna
    m.fuso('scafo',[(-.05,.1,.1,0,0),(.06,.15,.14,.02,0),(.3,.13,.13,.02,0)],6,0,(0,.04,zc)); m.fuso('vetro',[(.3,.12,.12,.02,0),(.42,.09,.09,.01,0),(.47,.03,.03,0,0)],6,0,(0,.04,zc))
    m.fuso('scuro',[(-.08,.09,.09,0,0),(.2,.09,.09,0,0)],8,0,(0,.03,-zc)); m.cassa('luce',(.21,.03,-zc),(.02,.08,.08))
    if tipo=='cesello':
        for z in(-largo,largo): m.fuso('scuro',[(.45,.045,.045,0,0),(.8,.035,.035,0,0)],6,0,(0,0,z)); m.fuso('luce',[(.8,.03,.03,0,0),(.84,.012,.012,0,0)],6,0,(0,0,z))
        for s in(-1,1): m.loft('accento',[[(-.35,.02,s*largo),(-.05,.02,s*largo),(-.05,-.02,s*largo),(-.35,-.02,s*largo)],[(.02,.012,s*(largo+.3)),(.16,.012,s*(largo+.3)),(.16,-.012,s*(largo+.3)),(.02,-.012,s*(largo+.3))]])
    if tipo=='maglio':
        for z in(-largo,largo): m.cassa('accento',(.6,0,z),(.2,.26,.2)); m.fuso('luce',[(.7,.05,.05,0,0),(.74,.03,.03,0,0)],6,0,(0,0,z)); m.cassa('scafo',(-.05,0,z*1.28),(.4,.12,.1)); m.fuso('scuro',[(.14,.05,.05,0,0),(.24,.02,.02,0,0)],6,0,(0,0,z*1.28))
    if tipo=='trivella':
        m.fuso('scuro',[(.3,.17,.17,0,0),(.42,.2,.2,0,0),(.5,.2,.2,0,0)],10,0); 
        for i in range(5): m.fuso('accento' if i%2 else 'scafo',[(.5+i*.09,.18-i*.036,.18-i*.036,0,0),(.55+i*.09,.19-i*.036,.19-i*.036,0,0),(.59+i*.09,.13-i*.03,.13-i*.03,0,0)],10,i*.3)
        for s in(-1,1):
            for k in(0,1): m.fuso('scafo',[(-.2,.05,.05,0,0),(.2,.055,.055,0,0),(.3,.015,.015,0,0)],6,0,(0,.08-k*.16,s*(largo+.16)))
            m.cassa('scuro',(0,0,s*(largo+.13)),(.2,.28,.05))
    m.salva(tipo)
# ---------------- IL CORO: tre petali di corallo attorno a un nucleo di vetro, avvolti a spirale.
def coro(tipo):
    m=M(); L,tw,rag,extra={'eco':(.95,.9,.36,0),'canone':(1.05,.55,.46,3),'requiem':(1.0,.25,.52,6)}[tipo]
    m.fuso('vetro',[(-.42,.03,.03,0,0),(-.25,.13,.13,0,0),(.0,.18,.18,0,0),(.25,.1,.1,0,0),(.5,.015,.015,0,0)],7,.2)
    for k in range(3):
        pts=[];rr=[]
        for i in range(12):
            u=i/11; a=2*math.pi*k/3+math.pi/2+tw*(u-.4)*1.6; r=rag*math.sin(math.pi*(.12+.8*u))**.8
            pts.append((-L*.55+L*1.25*u,r*math.sin(a)*.62,r*math.cos(a))); rr.append(.1*math.sin(math.pi*(.1+.86*u))+.008)
        m.tubo('corallo',pts,rr,6); m.tubo('luce',[(p[0],p[1]*1.17,p[2]*1.17) for p in pts[4:9]],.02,4)
        for i in(3,5,7): p=np.array(pts[i]); q=p*np.array([1,1.42,1.42])+np.array([-.16,0,0]); m.tubo('corallo',[p,(p+q)/2+np.array([.02,0,0]),q],[.045,.03,.004],5)
        for i in(4,6): m.tubo('scuro',[np.array(pts[i])*np.array([1,.3,.3]),pts[i]],.022,4)
    for k in range(extra):
        a=2*math.pi*(k+.5)/extra; r=.27; m.fuso('vetro',[(-.1,.01,.01,0,0),(.05,.05,.05,0,0),(.28,.006,.006,0,0)],5,0,(0,r*.62*math.sin(a),r*math.cos(a)))
    m.fuso('motore',[(-.5,.02,.02,0,0),(-.44,.075,.075,0,0),(-.4,.05,.05,0,0)],7)
    m.salva(tipo)
# ---------------- NAVI MADRI (gli esagoni sono quelli di regole.gd)
def cantiere():
    m=M(); ring=[]; q,r=DIR[4][0]*2,DIR[4][1]*2
    for d in range(6):
        for _ in range(2): ring.append((q,r)); q+=DIR[d][0]; r+=DIR[d][1]
    spicchi=[DIR[0],DIR[2],DIR[4]]; rn=np.random.RandomState(4); cor=[(DIR[d][0]*2,DIR[d][1]*2) for d in range(6)]
    for i,h in enumerate(ring):
        c=cen(*h); hang=h in(cor[1],cor[5]); torr=h in(cor[0],cor[2],cor[4])
        m.prisma('scuro',c,.93,-.32,-.12); m.prisma('scafo',c,.97,-.14,.16 if hang else .3,.9)
        a=cen(*ring[i-1]); m.tubo('scuro',[(a+c)/2+(c-a)*k+np.array([0,.02,0]) for k in(-.3,.3)],.24,6)
        if hang:
            m.prisma('scuro',c,.72,.12,.2); m.prisma('luce',c,.2,.19,.23,.2,.01)
            for k in range(6): t=math.pi/3*k; m.cassa('luce',(c[0]+.55*math.cos(t),.21,c[2]+.55*math.sin(t)),(.08,.03,.08))
            for s in(-1,1): m.cassa('accento',(c[0],.3,c[2]+s*.62),(.8,.22,.1))
        else:
            for _ in range(9): t=rn.rand(3); m.cassa(['scafo','scuro','accento'][rn.choice(3,p=[.55,.35,.1])],(c[0]+(t[0]-.5)*.95,.33,c[2]+(t[1]-.5)*.95),(.1+.25*t[2],.08+.22*rn.rand(),.1+.2*rn.rand()))
        if not hang and not torr: m.tubo('scafo',[c+np.array([.2,.3,0]),c+np.array([.2,1.05,0])],.035,4); m.tubo('accento',[c+np.array([-.3,1.0,0]),c+np.array([.75,1.0,0])],.03,4); m.tubo('scuro',[c+np.array([.7,1.0,0]),c+np.array([.7,.6,0])],.012,4)
    for h in spicchi:
        c=cen(*h); m.tubo('scafo',[c*.35,c*1.6],.2,6)
        m.fuso('accento',[(-.4,.3,.3,0,0),(-.3,.42,.42,0,0),(.3,.42,.42,0,0),(.4,.3,.3,0,0)],10,0,tuple(c+np.array([0,.1,0])))
        for x in(-.16,.0,.16): m.fuso('luce',[(x-.03,.44,.44,0,0),(x+.03,.44,.44,0,0)],10,0,tuple(c+np.array([0,.1,0])))
    m.prisma('scafo',(0,0,0),.8,-.4,.5,.6); m.prisma('scuro',(0,0,0),.5,.45,.85,.4); m.prisma('vetro',(0,0,0),.36,.83,1.0,.28); m.tubo('scuro',[(0,1,0),(0,1.7,0)],.02,4)
    m.salva('cantiere')
def guglia():
    m=M(); rn=np.random.RandomState(9)
    m.fuso('vetro',[(-.95,.05,.05,0,0),(-.5,.5,.5,0,0),(0,.68,.68,0,0),(.5,.5,.5,0,0),(.95,.05,.05,0,0)],9,.1)
    for d in range(6):
        c=cen(*DIR[d]); 
        if d in(1,5): # approdi
            m.prisma('corallo',c,.95,-.2,.12,.86); m.prisma('scuro',c,.66,.1,.16,.62,.02); m.prisma('luce',c,.18,.15,.2,.16,.01)
            for k in range(6): t=math.pi/3*k; p=c+np.array([.74*math.cos(t),.1,.74*math.sin(t)]); m.tubo('corallo',[p,p+np.array([0,.25,0]),p+np.array([-.12*math.cos(t),.45,-.12*math.sin(t)])],[.09,.06,.01],5)
        else:
            m.prisma('corallo',c,.96,-.3,.26,.7,.1)
            for _ in range(7): t=rn.rand(2)*6.28; R=.55*rn.rand(); p=c+np.array([R*math.cos(t[0]),.2,R*math.sin(t[0])]); h=.3+.7*rn.rand(); m.tubo('corallo',[p,p+np.array([.05,h*.6,0]),p+np.array([.12*math.cos(t[1]),h,.12*math.sin(t[1])])],[.1,.06,.008],5)
    for d in(0,2,4):
        D=np.array(DIR[d]); E=np.array(DIR[d+1]); H=[D,2*D,3*D,3*D+E]; C=[cen(*h) for h in H]
        curva=[]; 
        for i in range(3):
            for u in np.linspace(0,1,7,endpoint=i==2): curva.append(C[i]*(1-u)+C[i+1]*u)
        curva=[sum(curva[max(0,i-2):i+3])/len(curva[max(0,i-2):i+3]) for i in range(len(curva))]; n=len(curva)
        for k in range(3):
            pts=[];rr=[]
            for i,p in enumerate(curva):
                u=i/(n-1); t=(curva[min(i+1,n-1)]-curva[max(i-1,0)]); t/=np.linalg.norm(t); s=np.cross([0,1,0],t); a=2*math.pi*k/3+u*5; R=.42*(1-.35*u)
                pts.append(p+s*R*math.cos(a)+np.array([0,R*.8*math.sin(a),0])); rr.append(.3*(1-.5*u))
            m.tubo('corallo',pts,rr,7); m.tubo('luce',[p*np.array([1,1.0,1])+np.array([0,.2*(1-.5*i/n),0]) for i,p in enumerate(pts)][4:-3],.03,4)
        for i in range(3,n-1,2): p=curva[i]; h=.55+.4*rn.rand(); m.tubo('corallo',[p,p+np.array([.03,h*.7,.02]),p+np.array([-.1,h,.1])],[.11,.07,.006],5)
        m.fuso('vetro',[(-.45,.02,.02,0,0),(0,.36,.36,0,0),(.45,.02,.02,0,0)],7,0,tuple(C[2]+np.array([0,.45,0])))
        m.fuso('vetro',[(-.2,.02,.02,0,0),(0,.2,.2,0,0),(.2,.02,.02,0,0)],6,0,tuple(C[3]+np.array([0,.4,0])))
    m.salva('guglia')
for t in('cesello','maglio','trivella'): lega(t)
for t in('eco','canone','requiem'): coro(t)
cantiere(); guglia()
rn=np.random.RandomState(2)
for k in range(3):   # asteroidi
    m=M(); n,h=12,7; P=[[None]*n for _ in range(h+1)]
    f=rn.randn(6,3); g=lambda v:1+.16*sum(math.sin(2.2*np.dot(f[i],v)+i) for i in range(6))/1.6
    for i in range(h+1):
        for j in range(n): a=math.pi*i/h; b=2*math.pi*j/n; v=np.array([math.sin(a)*math.cos(b),math.cos(a),math.sin(a)*math.sin(b)]); P[i][j]=v*g(v)*np.array([.5,.4,.45])
    for i in range(h):
        for j in range(n): m.fuori('scafo',[P[i][j],P[i][(j+1)%n],P[i+1][(j+1)%n],P[i+1][j]],np.zeros(3))
    m.salva(f'roccia{k}')
