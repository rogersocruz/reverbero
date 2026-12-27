#!/usr/bin/env python3
"""Gera assets/ (modelos, texturas e sons provisorios). O jogo NAO precisa deste script para rodar.
Entrada: malhas originais do Meshy em SRC. pip install trimesh fast-simplification embreex numpy scipy pillow"""
import json,struct,glob,sys,os,numpy as np,trimesh,fast_simplification as fs
from PIL import Image
from scipy.io import wavfile
from scipy.signal import butter,sosfilt
SRC=sys.argv[1] if len(sys.argv)>1 else "/mnt/user-data/uploads/"
OUT=os.path.join(os.path.dirname(os.path.abspath(__file__)),"..","assets")
R=np.random.default_rng(7)
def lin(h): return [((int(h[i:i+2],16)/255+.055)/1.055)**2.4 for i in(0,2,4)]
COR={"pele":("c2ada0",.8),"cabelo":("23211f",.7),"camisa":("6f7c7e",.9),"calca":("3f4b4d",.9),"sapato":("2a3132",.7),
 "osso":("b9beb8",.55),"concreto":("8d9896",.85),"aco":("7f8b8d",.35),"tela":("10191a",.2),"ambar":("d18f4a",.5),"tecido":("77868a",.95),"madeira":("8a7f70",.8),"lencol":("a5afaf",.95)}

# ---------- escritor de glTF binario (com esqueleto opcional) ----------
def glb(path,parts,joints=None):
    """parts: [(material, V, N, F, cor_vertice|None, J|None, W|None)]; joints: [(nome,pai,pos)]"""
    B=bytearray(); bv=[];ac=[]
    def add(a,ct,ty,tg=None,mm=False):
        while len(B)%4: B.append(0)
        o=len(B); B.extend(a.tobytes()); d={"buffer":0,"byteOffset":o,"byteLength":a.nbytes}
        if tg: d["target"]=tg
        bv.append(d); x={"bufferView":len(bv)-1,"componentType":ct,"count":len(a),"type":ty}
        if mm: x["min"]=a.min(0).tolist(); x["max"]=a.max(0).tolist()
        ac.append(x); return len(ac)-1
    prim=[];mats=[]
    for m,V,N,F,C,J,W in parts:
        at={"POSITION":add(V.astype('<f4'),5126,"VEC3",34962,True),"NORMAL":add(N.astype('<f4'),5126,"VEC3",34962)}
        if C is not None: at["COLOR_0"]=add(np.c_[C,C,C,np.ones(len(C))].astype('<f4'),5126,"VEC4",34962)
        if J is not None: at["JOINTS_0"]=add(J.astype('<u2'),5123,"VEC4",34962); at["WEIGHTS_0"]=add(W.astype('<f4'),5126,"VEC4",34962)
        c,r=COR[m]; M={"name":m,"pbrMetallicRoughness":{"baseColorFactor":lin(c)+[1],"roughnessFactor":r,"metallicFactor":0}}
        if m=="ambar": M["emissiveFactor"]=lin(c)
        mats.append(M); prim.append({"attributes":at,"indices":add(F.astype('<u4').ravel(),5125,"SCALAR",34963),"material":len(mats)-1})
    nodes=[{"name":os.path.basename(path)[:-4],"mesh":0}]; g={"asset":{"version":"2.0"},"scene":0,"scenes":[{"nodes":[0]}],"meshes":[{"name":nodes[0]["name"],"primitives":prim}],"materials":mats}
    if joints:
        P=np.array([j[2] for j in joints]); nodes[0]["skin"]=0
        for n,p,pos in joints: nodes.append({"name":n,"translation":(np.array(pos)-(P[p] if p>=0 else 0)).tolist()})
        for i,(n,p,_) in enumerate(joints):
            if p>=0: nodes[p+1].setdefault("children",[]).append(i+1)
            else: g["scenes"][0]["nodes"].append(i+1)
        I=np.tile(np.eye(4),(len(P),1,1)); I[:,3,:3]=-P
        g["skins"]=[{"joints":list(range(1,len(P)+1)),"skeleton":1,"inverseBindMatrices":add(I.reshape(-1,16).astype('<f4'),5126,"MAT4")}]
    g.update(nodes=nodes,accessors=ac,bufferViews=bv,buffers=[{"byteLength":len(B)}])
    j=json.dumps(g).encode(); j+=b" "*(-len(j)%4); B+=b"\0"*(-len(B)%4)
    open(path,"wb").write(struct.pack("<III",0x46546C67,2,28+len(j)+len(B))+struct.pack("<II",len(j),0x4E4F534A)+j+struct.pack("<II",len(B),0x4E4942)+bytes(B))

def ao(m,V,N,k=48):
    """oclusao por vertice: da volume ao rosto e as dobras sob luz difusa"""
    d=R.normal(size=(k,3)); d/=np.linalg.norm(d,axis=1,keepdims=True); o=np.zeros(len(V))
    for x in d:
        s=np.sign(N@x); s[s==0]=1; o+=m.ray.intersects_any(V+N*.004,x*s[:,None])
    return np.clip(1-.95*o/k,.3,1)

def carrega(g,alvo,eixo,tam):
    m=trimesh.load(sorted(glob.glob(SRC+g))[0],force="mesh"); v,f=np.array(m.vertices,'f4'),np.array(m.faces)
    v,f=fs.simplify(v,f,target_count=alvo); v=v.astype(float)
    if g.endswith(".stl"): v=np.c_[v[:,0],v[:,2],-v[:,1]]
    lo,hi=v.min(0),v.max(0); v-=[(lo[0]+hi[0])/2,lo[1],(lo[2]+hi[2])/2]; v*=tam/(hi-lo)[eixo]
    return trimesh.Trimesh(v,f)

# ---------- pessoas ----------
def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def pessoa(nome,g,h,k,fem=False):
    m=carrega(g,9000,1,h); V=np.array(m.vertices); x,y,z=V.T; ax=abs(x)
    xb=np.interp(y,*k["xb"]); braco=(ax>xb)&(y<k["ombro"][1]+.02)
    names=["hips","chest","neck","head"]+[a+s for s in("_l","_r") for a in("arm","fore","thigh","shin")]
    J=[("hips",-1,(0,k["hip"],0)),("chest",0,(0,k["hip"]+.14,0)),("neck",1,(0,k["neck"],-.03)),("head",2,(0,k["neck"]+.05,-.02))]
    for s,q in(("_l",1),("_r",-1)):
        b=len(J); f=lambda p:(q*p[0],p[1],p[2])
        J+=[("arm"+s,1,f(k["ombro"])),("fore"+s,b,f(k["cotov"])),("thigh"+s,0,f(k["coxa"])),("shin"+s,b+2,f(k["joelho"]))]
    W=np.zeros((len(V),len(J)))
    w_head=ss(k["neck"]+.0,k["neck"]+.06,y); w_neck=ss(k["neck"]-.05,k["neck"]+.0,y)*(1-w_head); up=ss(k["hip"]+.02,k["hip"]+.2,y)
    lado=np.where(x>0,4,8); id_=np.arange(len(V))
    a=np.where(y>k["axila"],ss(xb-.035,xb+.05,ax),braco*1.)*(y<k["ombro"][1]+.06); a=np.where(w_head+w_neck>.01,0,a)
    fo=ss(k["cotov"][1]+.05,k["cotov"][1]-.05,y)
    W[id_,lado]+=a*(1-fo); W[id_,lado+1]+=a*fo; c=1-a
    perna=ss(k["coxa"][1]+.06,k["coxa"][1]-.12,y); lr=ss(-.03,.03,x); sh=ss(k["joelho"][1]+.07,k["joelho"][1]-.07,y)
    for q,l in((4,lr),(8,1-lr)): W[:,q+2]+=c*perna*l*(1-sh); W[:,q+3]+=c*perna*l*sh
    t=c*(1-perna); W[:,3]+=t*w_head; W[:,2]+=t*w_neck; r=t*(1-w_head-w_neck); W[:,1]+=r*up; W[:,0]+=r*(1-up)
    if fem:   # ombros e maxilar mais estreitos
        n=1-.09*ss(1.05,1.3,y)*(1-w_head); V[:,0]*=n*(1-.08*w_head*ss(1.56,1.48,y)); J=[(a,b,(p[0]*(.92 if "arm" in a or "fore" in a else 1),p[1],p[2])) for a,b,p in J]
    m=trimesh.Trimesh(V,m.faces,process=False); N=np.array(m.vertex_normals); C=ao(m,V,N)
    o=np.argsort(-W,axis=1)[:,:4]; w=np.take_along_axis(W,o,1); w/=w.sum(1,keepdims=True)
    q=m.triangles_center; fb=braco[m.faces].mean(1)>.5; mat=np.full(len(q),"camisa",object)
    mat[(q[:,1]<k["cinto"])&~fb]="calca"; mat[(q[:,1]<k["sap"][0])&(q[:,2]>k["sap"][1])]="sapato"; mat[fb&(q[:,1]<k["punho"])]="pele"
    H=q[:,1]>k["gola"]; mat[H]="pele"; mat[H&((q[:,1]>k["testa"])|((q[:,2]<k["nuca"][1])&(q[:,1]>k["nuca"][0])))]="cabelo"
    parts=[]
    for n in("pele","cabelo","camisa","calca","sapato"):
        F=m.faces[mat==n]; u,i=np.unique(F,return_inverse=True); parts.append((n,V[u],N[u],i.reshape(-1,3),C[u],o[u],w[u]))
    glb(f"{OUT}/models/{nome}.glb",parts,J); print(nome,len(m.faces))
pessoa("citizen_male","Meshy*.stl",1.78,dict(hip=.95,neck=1.49,axila=1.28,ombro=(.195,1.42,-.05),cotov=(.245,1.16,-.03),coxa=(.09,.9,0),joelho=(.1,.5,-.02),
 xb=([.7,.76,.95,1.1,1.28,1.5],[.21,.21,.235,.2,.172,.172]),cinto=.985,sap=(.085,-.04),punho=.945,gola=1.505,testa=1.715,nuca=(1.54,.035)))
pessoa("citizen_female","*Female*.glb",1.68,dict(hip=.92,neck=1.42,axila=1.22,ombro=(.17,1.35,-.06),cotov=(.235,1.1,-.05),coxa=(.09,.86,-.03),joelho=(.09,.47,-.05),
 xb=([.65,.7,.9,1.1,1.22,1.45],[.2,.2,.215,.182,.15,.15]),cinto=.95,sap=(.08,-.03),punho=.89,gola=1.43,testa=1.622,nuca=(1.47,.03)),True)

# ---------- objetos ----------
def normais(V,F):
    """media por AREA: faces grandes ficam perfeitamente planas"""
    t=V[F]; c=np.cross(t[:,1]-t[:,0],t[:,2]-t[:,0]); N=np.zeros_like(V)
    for k in range(3): np.add.at(N,F[:,k],c)
    return N/(np.linalg.norm(N,axis=1,keepdims=True)+1e-12)
def simples(nome,itens,occ=True):
    todo=trimesh.util.concatenate([m for _,m in itens]); parts=[]
    for n,m in itens:
        s=trimesh.graph.smooth_shade(m,angle=np.radians(40)); V=np.array(s.vertices); N=normais(V,np.array(s.faces))
        parts.append((n,V,N,np.array(s.faces),ao(todo,V,N,32) if occ else None,None,None))
    glb(f"{OUT}/models/{nome}.glb",parts); print(nome,sum(len(p[3]) for p in parts))
def cx(sx,sy,sz,x=0,y=0,z=0,r=.02,n=2):
    """caixa de cantos arredondados; y = base"""
    r=min(r,min(sx,sy,sz)/2*.999); L=np.array([sx,sy,sz])/2; i=L-r
    b=trimesh.creation.icosphere(1 if n<3 else 2,1.); d=b.vertices/np.linalg.norm(b.vertices,axis=1,keepdims=True)
    P=np.concatenate([d*r+i*np.array(s) for s in np.array(np.meshgrid([-1,1],[-1,1],[-1,1])).T.reshape(-1,3)])
    m=trimesh.convex.convex_hull(P); m.apply_translation([x,y+sy/2,z]); return m
def cil(r,h,x=0,y=0,z=0,n=16):
    m=trimesh.creation.cylinder(r,h,sections=n); m.apply_transform(trimesh.transformations.rotation_matrix(-np.pi/2,[1,0,0])); m.apply_translation([x,y+h/2,z]); return m
def tubo(P,r,n=10):
    P=np.array(P,float); T=np.gradient(P,axis=0); T/=np.linalg.norm(T,axis=1,keepdims=True); r=np.broadcast_to(r,len(P)); V=[]
    for p,t,q in zip(P,T,r):
        a=np.array([0,0,1.]); b=np.cross(t,a); b/=np.linalg.norm(b)
        V+=[p+q*(np.cos(o)*a+np.sin(o)*b) for o in np.arange(n)*2*np.pi/n]
    F=[[i*n+j,i*n+(j+1)%n,(i+1)*n+(j+1)%n] for i in range(len(P)-1) for j in range(n)]+[[i*n+j,(i+1)*n+(j+1)%n,(i+1)*n+j] for i in range(len(P)-1) for j in range(n)]
    e=(len(P)-1)*n; F+=[[0,j+1,j] for j in range(1,n-1)]+[[e,e+j,e+j+1] for j in range(1,n-1)]
    m=trimesh.Trimesh(V,F); trimesh.repair.fix_normals(m); return m
def L(ms): return trimesh.util.concatenate(ms)
# banco: arco unico extrudado, curva exata
from shapely.geometry import LineString
arc=[(-.72,0),(-.72,.28)]+[(-.72+.15-.15*np.cos(a),.28+.15*np.sin(a)) for a in np.linspace(0,np.pi/2,9)]; arc+= [(-a,b) for a,b in arc[::-1]]
b=trimesh.creation.extrude_polygon(LineString(arc).buffer(.03,cap_style=2,join_style=1),.42,engine="earcut") ; b.apply_translation([0,0,-.21]); simples("public_bench",[("concreto",b)])
P=[(0,.05,0),(0,3.6,0)]+[(.55*np.cos(a)-.55,3.6+.8*np.sin(a),0) for a in np.linspace(0,np.pi/2,12)[1:]]+[(-.75,4.4,0)]
lum=trimesh.creation.icosphere(2,1.); lum.apply_scale([.2,.055,.1]); cap=lum.copy(); lum.apply_translation([-.85,4.375,0]); cap.apply_scale([1.06,1,1.06]); cap.apply_translation([-.85,4.405,0])
simples("street_lamp",[("aco",L([tubo(P,np.interp(np.arange(len(P)),[0,1,len(P)-1],[.055,.04,.025])),cil(.12,.06),cap])),("ambar",lum)])
tv=carrega("*Tv.glb",2500,0,.55); q,n,e=tv.triangles_center,tv.face_normals,tv.extents
s=(n[:,2]>.8)&(abs(q[:,0])<.39*e[0])&(abs(q[:,1]-.53*e[1])<.36*e[1])&(q[:,2]<.47*e[2])
sub=lambda m,s:m.submesh([np.where(s)[0]],append=True,repair=False)
simples("tv",[("osso",sub(tv,~s))]); print("tela z",q[s][:,2].mean(),"centro",q[s][:,:2].mean(0),"tam",np.ptp(q[s][:,:2],axis=0))
k=carrega("*Faca.glb",700,0,.30); c=k.triangles_center[:,0]<.05*.3; simples("kitchen_knife",[("aco",sub(k,c)),("osso",sub(k,~c))])
simples("bed",[("osso",cx(.95,.22,2.05,y=.08,r=.03)),("lencol",cx(.9,.17,1.98,y=.29,r=.06,n=3)),("tecido",cx(.93,.05,1.25,y=.43,z=.36,r=.02)),("osso",cx(.6,.1,.36,y=.45,z=-.75,r=.05,n=3))])
simples("chair",[("madeira",L([cx(.44,.04,.44,y=.43),cx(.44,.42,.035,y=.5,z=-.2)]+[cx(.04,.45,.04,x=a,z=d,r=.01) for a in(-.18,.18) for d in(-.18,.18)]))])
simples("table",[("osso",L([cil(.42,.03,y=.72,n=32),cil(.035,.7,y=.02),cil(.22,.025,n=28)]))])
simples("sofa",[("tecido",L([cx(1.5,.2,.8,y=.22,r=.06,n=3),cx(1.5,.42,.2,y=.36,z=-.3,r=.07,n=3)]+[cx(.16,.34,.8,x=a,y=.2,r=.06,n=3) for a in(-.7,.7)])),("madeira",cx(1.4,.2,.7,y=.02,r=.01))])
simples("tv_stand",[("osso",cx(1.1,.42,.5,r=.03))])
simples("kitchenette",[("osso",cx(1.5,.86,.6,r=.02)),("aco",L([cx(1.5,.03,.62,y=.86,r=.01),tubo([(-.35,.88,-.2),(-.35,1.1,-.2),(-.35,1.17,-.17),(-.35,1.18,-.1),(-.35,1.14,-.05)],.012)])),("tela",L([cil(.09,.006,x=x,y=.89) for x in(.25,.52)]))])
simples("sink",[("osso",cx(.7,.14,.46,y=.74,r=.05,n=3)),("tela",cx(.46,.012,.28,y=.875,z=.03,r=.005)),("aco",tubo([(0,.88,-.17),(0,1.03,-.17),(0,1.07,-.13),(0,1.04,-.07)],.012))])
simples("toilet",[("osso",L([cx(.36,.4,.5,r=.12,n=3),cx(.38,.03,.46,y=.41,z=.02,r=.015),cx(.38,.4,.16,y=.4,z=-.24,r=.04)]))])
simples("wardrobe",[("osso",L([cx(.6,2.2,.55,x=-.305,r=.01),cx(.6,2.2,.55,x=.305,r=.01)]))])
simples("cup",[("osso",cil(.04,.09,n=14)),("tela",cil(.034,.002,y=.0895,n=14))])

# ---------- texturas pequenas: limpas, so com variacao suave ----------
def tex(n,a): Image.fromarray(np.clip(a,0,255).astype('u1')).convert("RGB").save(f"{OUT}/textures/{n}.png")
def suave(s,k): a=np.asarray(Image.fromarray(R.random((k,k)).astype('f4')).resize((s,s),Image.BICUBIC)); return (a+np.roll(a,s//2,0)+np.roll(a,s//2,1))/3-.5
a=235+10*suave(128,8); a[:2]=175; a[:,:2]=175; a[2:4,2:]=248; tex("concrete",a)
a=240+6*suave(64,6); tex("plaster",a)
a=np.zeros((128,128)); 
for i in range(4): a[i*32:i*32+32]=222+5*i%13+4*np.sin(np.arange(128)/128*2*np.pi*(2+i))[None]; a[i*32]=165; a[i*32:i*32+32,(i*47)%128]=175
tex("floor",a)
a=np.full((64,64),238.); a[0]=a[:,0]=185; tex("tile",a)

# ---------- sons PROVISORIOS (trocar por gravacoes reais) ----------
S=22050
def wav(p,x,g=.5): x=x/(abs(x).max()+1e-9)*g; wavfile.write(f"{OUT}/audio/{p}.wav",S,(x*32767).astype('<i2'))
def ruido(d,lo,hi): return sosfilt(butter(2,[lo,hi],"band",fs=S,output="sos"),R.normal(size=int(d*S)))
for i in range(5):
    d=1.25+.12*i; t=np.linspace(0,1,int(d*S)); wav(f"body/inhale_{i}",ruido(d,500+40*i,2600)*np.sin(np.pi*t**.8)**1.6,.35)
    d=1.55+.12*i; t=np.linspace(0,1,int(d*S)); wav(f"body/exhale_{i}",ruido(d,250+30*i,1500)*np.sin(np.pi*t**.55)**1.7,.4)
t=np.arange(int(.5*S))/S; b=lambda o:np.where(t>o,np.sin(2*np.pi*48*(t-o))*np.exp(-(t-o)*22),0); wav("body/heart",b(0)+.7*b(.17),.8)
t=np.arange(int(.35*S))/S; wav("body/swallow",ruido(.35,150,700)*(np.exp(-((t-.08)/.02)**2)+.8*np.exp(-((t-.2)/.03)**2)),.35)
for i in range(4): t=np.arange(int(.16*S))/S; wav(f"body/step_{i}",ruido(.16,90+15*i,700)*np.exp(-t*38),.4)
def loop(x): n=S//2; f=np.linspace(0,1,n); x=x.copy(); x[:n]=x[:n]*f+x[-n:]*(1-f); return x[:-n]
wav("ambience/room",loop(ruido(6.5,40,130)+.0),.22); wav("ambience/street",loop(ruido(8.5,60,420)),.2)
wav("ambience/tv_rain",loop(ruido(5.5,900,6000)),.25); t=np.arange(int(5.5*S))/S; wav("ambience/tv_sea",loop(ruido(5.5,150,1200)*(.35+.65*np.sin(2*np.pi*t/5)**2)),.35); wav("ambience/tv_hum",loop(np.sin(2*np.pi*110*t)+.5*np.sin(2*np.pi*164.8*t)+.3*np.sin(2*np.pi*220.7*t)),.2)
t=np.linspace(0,1,int(3*S)); wav("ambience/city_breath",ruido(3,200,1300)*np.sin(np.pi*t)**2,.7)
