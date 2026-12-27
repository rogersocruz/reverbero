#!/usr/bin/env python3
"""Construtor de cabelos. Cada penteado = um conjunto de parametros. Ajusta-se a QUALQUER cabeca (mede o cranio por raios)."""
import numpy as np, trimesh, sys, os
from trimesh.proximity import closest_point
rad=np.radians
# linha do cabelo: azimute (0=frente, 180=nuca) -> elevacao em graus
LINHA=([0,24,40,54,64,72,80,90,104,116,132,180],[43,41,36,27,12,-6,-8,20,17,-14,-34,-38])
BASE=dict(part=(0,20),thick=.016,crown=.010,clumps=26,depth=.007,twist=.0,fringe=None,front_lift=0.,fall=None,fall_from=58,curl=0.,flare=.0,recede=0.,curls=0,curl_size=.03,buns=(),volume=0.,wave=0.,seed=1,sweep=0.)
ESTILOS={
 "curto_lateral":dict(part=(30,26),thick=.012,front_lift=.022,twist=.5,clumps=22),
 "penteado_tras":dict(part=(0,36),thick=.015,front_lift=.012,clumps=30,depth=.006),
 "raspado":dict(thick=.0075,crown=.004,clumps=0),
 "calvo_lados":dict(recede=1,part=(0,-32),thick=.013,clumps=24),
 "tigela":dict(part=(0,2),fringe=14,thick=.022,clumps=34,depth=.005,fall=-.045,fall_from=50,curl=-.012),
 "cacheado_curto":dict(curls=170,curl_size=.024,thick=.020,clumps=0,volume=.008),
 "cacheado_cheio":dict(curls=240,curl_size=.032,thick=.040,clumps=0,volume=.022,fringe=30),
 "chanel_reto":dict(part=(24,24),fall=-.115,thick=.018,clumps=30,curl=-.022,fall_from=54),
 "chanel_franja":dict(part=(0,4),fringe=12,fall=-.105,thick=.019,clumps=34,curl=-.018,fall_from=48),
 "ondas_viradas":dict(part=(-26,26),fall=-.125,thick=.022,clumps=20,depth=.011,curl=.034,wave=.010,volume=.006,fall_from=56),
 "coque_baixo":dict(part=(18,28),thick=.013,clumps=28,buns=[((0,-24,-1),.052,(1.15,.9,.9))]),
 "coque_alto":dict(part=(0,34),thick=.012,clumps=30,buns=[((0,66,-1),.050,(1,.85,1))]),
 "senhora_ondulado":dict(part=(20,24),curls=110,curl_size=.036,thick=.026,clumps=0,volume=.010,fall=-.03),
 "medio_solto":dict(part=(12,26),fall=-.155,thick=.017,clumps=24,depth=.010,wave=.008,curl=.006,fall_from=56)}

def ss(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def dir_(az,el): return np.stack([np.sin(az)*np.cos(el),np.sin(el),np.cos(az)*np.cos(el)],-1)

def cranio(m,c):
    """distancia centro->superficie, suavizada, em qualquer direcao"""
    A,E=np.meshgrid(np.linspace(-np.pi,np.pi,121),np.linspace(-np.pi/2,np.pi/2,61),indexing="ij"); D=dir_(A,E).reshape(-1,3)
    # raio de fora para dentro: pega a pele externa
    p,i,_=m.ray.intersects_location(c+D*.4,-D,multiple_hits=False); r=np.full(len(D),np.nan); r[i]=np.linalg.norm(p-c,axis=1); r=r.reshape(A.shape); r=np.where(np.isnan(r),np.nanmedian(r),r)
    from scipy.ndimage import gaussian_filter; r=gaussian_filter(r,(3,2),mode=("wrap","nearest"))
    from scipy.interpolate import RegularGridInterpolator as I; f=I((np.linspace(-np.pi,np.pi,121),np.linspace(-np.pi/2,np.pi/2,61)),r)
    return lambda d:f(np.stack([np.arctan2(d[...,0],d[...,2]),np.arcsin(np.clip(d[...,1],-1,1))],-1))

def constroi(m,c,nu=132,nv=34,**k):
    k={**BASE,**k}; g=np.random.default_rng(k["seed"]); R=cranio(m,c)
    pz,px=rad(k["part"][1]),rad(k["part"][0]); P=np.array([np.sin(px),np.cos(px)*np.cos(pz),np.cos(px)*np.sin(pz)]); P/=np.linalg.norm(P)
    X=np.cross([0,1,0] if abs(P[1])<.95 else [0,0,1],P); X/=np.linalg.norm(X); Z=np.cross(P,X)
    u=np.arange(nu)*2*np.pi/nu
    lin=np.array(LINHA[1],float); az_=np.array(LINHA[0],float)
    if k["fringe"] is not None: lin=np.where(az_<50,k["fringe"],lin)
    if k["recede"]: lin=np.where(az_<60,58,lin)
    H=lambda d:np.degrees(np.arcsin(np.clip(d[...,1],-1,1)))-np.interp(np.degrees(abs(np.arctan2(d[...,0],d[...,2]))),az_,lin)
    # onde cada mecha sai do cranio
    ph=np.linspace(0,np.pi*.98,240); D=np.cos(ph)[:,None,None]*P+np.sin(ph)[:,None,None]*(np.cos(u)[None,:,None]*X+np.sin(u)[None,:,None]*Z)
    h=H(D); 
    if k["recede"]:   # calvo: so a coroa de cabelo; mechas nascem na borda da calvicie
        topo=np.degrees(np.arcsin(np.clip(D[...,1],-1,1)))
    fora=(h<0); fim=np.where(fora.any(0),fora.argmax(0),len(ph)-1); fim=np.maximum(fim,3)
    from scipy.ndimage import gaussian_filter1d as gf; fe=gf(fim.astype(float),1.0,mode="wrap")+(0 if k["curls"] or k["thick"]<.008 else 1)*2.6*np.sin(u*k["clumps"]*.5+3*np.sin(u*5))*g.uniform(.4,1.3,nu); fe=np.clip(fe,3,len(ph)*.74)
    ph_end=np.interp(fe,np.arange(len(ph)),ph)
    v=np.linspace(0,1,nv); ruido=gf(g.normal(size=nu),2.5,mode="wrap"); ruido/=abs(ruido).max()
    V=np.zeros((nv,nu,3)); T=np.zeros((nv,nu)); N=np.zeros((nv,nu,3))
    a_end=np.degrees(abs(np.arctan2(*(np.moveaxis((np.cos(ph_end)[:,None]*P+np.sin(ph_end)[:,None]*(np.cos(u)[:,None]*X+np.sin(u)[:,None]*Z))[:,[0,2]],1,0)))))
    cai=ss(k["fall_from"]-5,k["fall_from"]+5,a_end) if k["fall"] is not None else np.zeros(nu)
    vf=.55 if k["fall"] is not None else 1.
    for j in range(nv):
        t=v[j]; s=np.where(cai>.02,np.minimum(t/vf,1),t)
        lim=ph_end.copy()
        if k["fall"] is not None:   # a mecha deixa o cranio na altura da orelha e cai
            e=np.degrees(np.arcsin(np.clip(D[...,1],-1,1))); ab=(e<-2); q=np.where(ab.any(0),ab.argmax(0),len(ph)-1); q=gf(ph[q],2,mode="wrap"); lim=lim*(1-cai)+np.minimum(q,np.pi*.8)*cai
        phi=s*lim; d=np.cos(phi)[:,None]*P+np.sin(phi)[:,None]*(np.cos(u)[:,None]*X+np.sin(u)[:,None]*Z)
        b=c+d*R(d)[:,None]; n=d.copy(); el=d[:,1]
        th=k["thick"]+k["crown"]*np.clip(el,0,1)+k["volume"]*(1-abs(el-.2))
        az=np.degrees(np.arctan2(d[:,0],d[:,2])); th=th+k["front_lift"]*np.exp(-(az/42)**2)*ss(.25,.75,s)*(1-ss(.9,1,s)*.6)
        borda=np.where(cai>.5,1,1-ss(.62,1,s)*.93); th=th*borda
        if k["fall"] is not None:
            w=np.clip((t-vf)/(1-vf),0,1)*cai; Lc=(b[:,1]-(c[1]+k["fall"]))
            Lc=np.maximum(Lc,.01)*(1+.05*ruido); out=np.stack([d[:,0],0*d[:,0],d[:,2]],1); out/=np.linalg.norm(out,axis=1,keepdims=True)+1e-9
            b=b+np.array([0,-1,0])*(Lc*w)[:,None]+out*(k["curl"]*w**2.2+k["wave"]*np.sin(w*8)+.006*np.sin(w*np.pi))[:,None]
            n=n*(1-w[:,None])+out*w[:,None]; n/=np.linalg.norm(n,axis=1,keepdims=True); th=th*(1-ss(.75,1,w)*.55)
        if k["clumps"]:
            f=u*k["clumps"]/2+k["twist"]*t*3+ruido*1.4+k["wave"]*60*np.sin(t*7); cr=abs(np.cos(f)); fino=abs(np.cos(f*2.6+1)); th=th+k["depth"]*ss(.05,.4,t)*((cr**.6-.65)+.35*(fino**.7-.6))*np.minimum(1,borda+.3)
        T[j]=th; V[j]=b; N[j]=n
    O=V+N*np.maximum(T,.0025)[...,None]
    if k["curls"]:
        q=O.reshape(-1,3); i=g.permutation(len(q)); C=[]
        for a in i:
            if len(C)>=k["curls"]: break
            if not C or np.min(np.linalg.norm(np.array(C)-q[a],axis=1))>k["curl_size"]*.55: C.append(q[a])
        C=np.array(C); rr=k["curl_size"]*g.uniform(.75,1.15,len(C)); dd=np.linalg.norm(q[:,None]-C[None],axis=2); inc=np.sqrt(np.clip(1-(dd/rr)**2,0,1))*rr*.62; esp=.0035*np.cos(dd/rr*9)
        w=inc.argmax(1); O=(q+N.reshape(-1,3)*(inc.max(1)+esp[np.arange(len(q)),w]-.006)[:,None]).reshape(O.shape)
    I=V-N*.006
    vt=np.concatenate([O.reshape(-1,3),I.reshape(-1,3)]); n0=nv*nu; F=[]
    id_=lambda j,i:j*nu+(i%nu); jj,ii=np.meshgrid(np.arange(nv-1),np.arange(nu),indexing="ij"); a,b_,c_,d_=id_(jj,ii),id_(jj,ii+1),id_(jj+1,ii),id_(jj+1,ii+1)
    q=np.concatenate([np.stack([a,c_,b_],-1).reshape(-1,3),np.stack([b_,c_,d_],-1).reshape(-1,3)]); F=[q,q[:,::-1]+n0]
    e=id_(nv-1,np.arange(nu)); f=np.roll(e,-1); F+=[np.stack([e,e+n0,f],1),np.stack([f,e+n0,f+n0],1)]; F=np.concatenate(F)
    if k["recede"]:  # abre o topo
        dv=(vt-c)/np.linalg.norm(vt-c,axis=1,keepdims=True); el=np.degrees(np.arcsin(dv[:,1])); az=abs(np.degrees(np.arctan2(dv[:,0],dv[:,2]))); F=F[(el[F]<np.interp(az,[0,58,72,110,180],[-90,-90,34,40,44])[F]).all(1)]
    ms=[trimesh.Trimesh(vt,F)]
    for (az,el,_),r,esc in k["buns"]:
        s=trimesh.creation.icosphere(4,1.); q=s.vertices; an=np.arctan2(q[:,2],q[:,0]); s.vertices=q*(1+.07*(abs(np.cos(an*3+q[:,1]*3.4))**.6-.6))[:,None]*r*np.array(esc)
        d=dir_(np.pi+rad(az),rad(el)); s.apply_translation(c+d*(R(d)+r*.72)); ms.append(s)
    m=trimesh.util.concatenate(ms); m.update_faces(m.nondegenerate_faces()); m.merge_vertices(); m.fix_normals(); return m

def leve(h,n=2600):
    """reduz triangulos para o nivel PS2"""
    import fast_simplification as fs
    v,f=fs.simplify(np.array(h.vertices,"f4"),np.array(h.faces),target_count=min(n,len(h.faces)-1)); return trimesh.Trimesh(v,f)

def foto(partes,c,az,w=300,cam=.62,fov=26):
    """render por raios: partes=[(malha,cor)]"""
    a=rad(az); fr=np.array([np.sin(a)*np.cos(.12),np.sin(.12),np.cos(a)*np.cos(.12)]); c=c-np.array([0,.035,0]); o=c+fr*1.0; r_=np.cross([0,1,0],fr); r_/=np.linalg.norm(r_); up=np.cross(fr,r_)
    s=np.tan(rad(fov/2)); X,Y=np.meshgrid(np.linspace(-s,s,w),np.linspace(s,-s,w)); D=(X[...,None]*r_+Y[...,None]*up-fr).reshape(-1,3); D/=np.linalg.norm(D,axis=1,keepdims=True)
    img=np.full((w*w,3),[.40,.47,.48]); z=np.full(w*w,9.); L=np.array([.35,.75,.5])@np.stack([r_,up,fr]); L/=np.linalg.norm(L); todo=trimesh.util.concatenate([p[0] for p in partes])
    for m,cor in partes:
        p,i,t=m.ray.intersects_location(np.tile(o,(len(D),1)),D,multiple_hits=False); dz=np.linalg.norm(p-o,axis=1); ok=dz<z[i]; p,i,t=p[ok],i[ok],t[ok]; z[i]=dz[ok]
        b=trimesh.triangles.points_to_barycentric(m.triangles[t],p); n=(m.vertex_normals[m.faces[t]]*b[...,None]).sum(1); n/=np.linalg.norm(n,axis=1,keepdims=True); n*=np.sign(-(n*D[i]).sum(1))[:,None]
        sm=todo.ray.intersects_any(p+n*.0015,np.tile(L,(len(p),1))); dif=np.clip(n@L,0,1)*np.where(sm,.25,1); img[i]=np.array(cor)*(.32+.22*np.clip(n[:,1],-1,1)+.75*dif)[:,None]
    return (np.clip(img.reshape(w,w,3),0,1)**(1/1.5)*255).astype("u1")
