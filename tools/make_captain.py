"""Draws the portraits of Captain Chuckaway in game/ui/captain. He is sculpted here and lit in Blender.

It needs a Python with Blender (bpy), numpy, scipy and Pillow. A graphics card makes it quicker.
Run it once for each mood: python tools/make_captain.py proud (or smug, or sheepish)
More settings, in order: size, samples, file to save, and how fine the sculpt is.
"""
import sys, os, math, numpy as np
HERE=os.path.join(os.path.dirname(os.path.dirname(os.path.abspath(__file__))),'game/ui/captain')
from PIL import Image
from scipy import ndimage as ndi
from scipy.interpolate import make_interp_spline
F=np.float32
MOODS=dict(
 proud=dict(yaw=20,pitch=-7,roll=-4,cap=(0,0,0),up=(14,24),lo=(-30,-26),roll_lid=(-5,4),gaze=(30,3),
   brow=[(0.62,0.70,0.60,-4),(0.70,0.90,0.78,6)],cheek=0.02,mouth=dict(w=.36,c=.07,skew=.055,hu=.03,hl=.10,teeth=1,x=.05),
   tip=0.10,drop=0,body=0.02,sweat=0),
 smug=dict(yaw=15,pitch=-10,roll=6,cap=(0,0,-2),up=(-24,-24),lo=(-20,-20),arch=1,roll_lid=(5,-5),gaze=(24,-8),
   brow=[(0.74,0.88,0.72,0),(0.76,0.90,0.74,0)],cheek=0.16,mz=.075,mouth=dict(w=.49,c=.17,skew=.15,hu=.012,hl=.024,teeth=0,x=.07,z=-.09,lip=1.25),
   tip=0.24,drop=0,body=0,sweat=0),
 sheepish=dict(yaw=12,pitch=5,roll=-7,cap=(2,2,-9),up=(42,46),lo=(-42,-42),roll_lid=(-10,10),gaze=(33,10),
   brow=[(0.92,0.76,0.56,0),(0.94,0.78,0.58,0)],cheek=-0.01,mouth=dict(w=.44,c=.02,skew=0,hu=.085,hl=.085,teeth=2,x=.0,wob=.028),
   tip=-0.36,drop=1,body=.10,sweat=1))

# ------------------------------------------------------------------ field tools
def smin(a,b,k):
    h=np.maximum(k-np.abs(a-b),0)/k; return np.minimum(a,b)-h*h*k*.25
def smax(a,b,k): return -smin(-a,-b,k)
class Grid:
    def __init__(s,lo,hi,h):
        s.lo=np.array(lo,F); s.h=h; n=((np.array(hi)-lo)/h).astype(int)+1
        ax=[np.arange(n[i],dtype=F)*h+lo[i] for i in range(3)]
        s.X,s.Y,s.Z=np.meshgrid(*ax,indexing='ij'); s.AX=np.abs(s.X)
    def ell(s,c,r,sym=False,X=None):
        X=(s.AX if sym else s.X) if X is None else X
        x,y,z=X-c[0],s.Y-c[1],s.Z-c[2]
        k0=np.sqrt((x/r[0])**2+(y/r[1])**2+(z/r[2])**2); k1=np.sqrt((x/r[0]**2)**2+(y/r[1]**2)**2+(z/r[2]**2)**2)
        return (k0*(k0-1)/(k1+1e-6)).astype(F)
    def cap(s,a,b,r,r2=None,sym=False):
        a=np.array(a,F);b=np.array(b,F);d=b-a;r2=r if r2 is None else r2
        x,y,z=(s.AX if sym else s.X)-a[0],s.Y-a[1],s.Z-a[2]
        t=np.clip((x*d[0]+y*d[1]+z*d[2])/(d@d),0,1)
        return (np.sqrt((x-t*d[0])**2+(y-t*d[1])**2+(z-t*d[2])**2)-(r+(r2-r)*t)).astype(F)
    def at(s,v,p,order=1): return ndi.map_coordinates(v,((np.asarray(p)-s.lo)/s.h).T,order=order,mode='nearest')
    def front(s,v,x,z,lift=0):
        """first surface hit coming from the camera side, with its normal"""
        x=np.atleast_1d(np.asarray(x,float));z=np.atleast_1d(np.asarray(z,float));n=v.shape[1]
        ys=np.arange(n); P=np.stack([np.repeat(x[:,None],n,1),np.repeat((s.lo[1]+ys*s.h)[None],len(x),0),np.repeat(z[:,None],n,1)],-1)
        val=s.at(v,P.reshape(-1,3)).reshape(len(x),n); i=np.argmax(val<0,1); i=np.where(i==0,n-2,i)
        r=np.arange(len(x)); a=val[r,i-1];b=val[r,i]; y=s.lo[1]+(i-1+np.clip(a/(a-b+1e-9),0,1))*s.h
        p=np.stack([x,y,z],-1); e=s.h*1.5
        N=np.stack([s.at(v,p+np.eye(3)[k]*e)-s.at(v,p-np.eye(3)[k]*e) for k in range(3)],-1); N/=np.linalg.norm(N,axis=1,keepdims=True)+1e-9
        return p+N*lift,N
def nets(v,g):
    s=v<0; c=sum(s[i:s.shape[0]-1+i,j:s.shape[1]-1+j,k:s.shape[2]-1+k].astype(np.uint8) for i in(0,1) for j in(0,1) for k in(0,1))
    act=(c>0)&(c<8); I=np.stack(np.nonzero(act),-1); idx=np.full(act.shape,-1,np.int64); idx[act]=np.arange(len(I))
    acc=np.zeros((len(I),3)); cnt=np.zeros(len(I))
    for ax in range(3):
        o=[a for a in range(3) if a!=ax]
        for p in(0,1):
            for q in(0,1):
                a=np.zeros(3,int);a[o[0]]=p;a[o[1]]=q;b=a.copy();b[ax]=1
                va=v[tuple((I+a).T)];vb=v[tuple((I+b).T)];m=(va<0)!=(vb<0);t=np.where(m,va/(va-vb+1e-12),0)
                acc+=m[:,None]*(a+t[:,None]*(b-a));cnt+=m
    V=g.lo+g.h*(I+acc/cnt[:,None]); Q=[]
    for ax in range(3):
        u,w=(ax+1)%3,(ax+2)%3; A=np.moveaxis(s,(ax,u,w),(0,1,2)); m=A[:-1,1:-1,1:-1]!=A[1:,1:-1,1:-1]
        i,j,k=np.nonzero(m); j+=1;k+=1; ins=A[i,j,k]; ID=np.moveaxis(idx,(ax,u,w),(0,1,2))
        q=np.stack([ID[i,j-1,k-1],ID[i,j,k-1],ID[i,j,k],ID[i,j-1,k]],-1); q[~ins]=q[~ins][:,::-1]; Q.append(q)
    return V,np.concatenate(Q)
def hexc(h):
    c=np.array([int(h[i:i+2],16)/255 for i in(1,3,5)]); return np.where(c<=.04045,c/12.92,((c+.055)/1.055)**2.4)
def mix(a,b,t): t=np.asarray(t)[...,None]; return a*(1-t)+b*t
def sst(a,b,x): t=np.clip((x-a)/(b-a),0,1); return t*t*(3-2*t)
def spline(P,n,k=3):
    P=np.array(P,float); t=np.r_[0,np.cumsum(np.linalg.norm(np.diff(P,axis=0),axis=1))]; t/=t[-1]
    return make_interp_spline(t,P,k=min(k,len(P)-1))(np.linspace(0,1,n))
def interp(v,n): return np.interp(np.linspace(0,1,n),np.linspace(0,1,len(v)),v)
def nrm(v): return v/(np.linalg.norm(v,axis=-1,keepdims=True)+1e-9)

# ------------------------------------------------------------------ scene
def build(mood,size,samples,out,h):
    import bpy
    from mathutils import Matrix,Vector
    M=MOODS[mood]; bpy.ops.wm.read_factory_settings(use_empty=True); sc=bpy.context.scene
    def mat(name,rough=.4,metal=0,coat=0,sss=0,sheen=0,emit=None,trans=0):
        m=bpy.data.materials.new(name); m.use_nodes=True; nt=m.node_tree; b=nt.nodes['Principled BSDF']
        a=nt.nodes.new('ShaderNodeAttribute'); a.attribute_name='Col'; nt.links.new(a.outputs['Color'],b.inputs['Base Color'])
        b.inputs['Roughness'].default_value=rough; b.inputs['Metallic'].default_value=metal
        b.inputs['Coat Weight'].default_value=coat; b.inputs['Coat Roughness'].default_value=.08
        if sss: b.inputs['Subsurface Weight'].default_value=sss; b.inputs['Subsurface Radius'].default_value=(1,.32,.18); b.inputs['Subsurface Scale'].default_value=.09
        if sheen: b.inputs['Sheen Weight'].default_value=sheen; b.inputs['Sheen Roughness'].default_value=.4
        if emit: b.inputs['Emission Color'].default_value=(1,1,1,1); b.inputs['Emission Strength'].default_value=emit
        if trans: b.inputs['Transmission Weight'].default_value=trans; b.inputs['IOR'].default_value=1.33
        return m
    MT=dict(skin=mat('skin',.47,coat=.05,sss=.22),hair=mat('hair',.33,coat=.12),gold=mat('gold',.24,metal=.72,coat=.3),cloth=mat('cloth',.5,sheen=.04,coat=.12),
        velvet=mat('velvet',.45,sheen=.05,coat=.2),gloss=mat('gloss',.12,coat=1),eye=mat('eye',.12,coat=1),tooth=mat('tooth',.2,coat=.6,emit=.2),glow=mat('glow',emit=2.2),
        silver=mat('silver',.25,metal=.7,coat=.3),drop=mat('drop',.03,coat=1,trans=.55),enamel=mat('enamel',.35,coat=.45))
    I4=Matrix.Identity(4)
    def obj(V,Q,col,m,mw=I4,smooth=True):
        V=np.asarray(V,np.float64);Q=np.asarray(Q,np.int32); me=bpy.data.meshes.new('m'); me.vertices.add(len(V)); me.vertices.foreach_set('co',V.ravel())
        k=Q.shape[1]; me.loops.add(Q.size); me.loops.foreach_set('vertex_index',Q.ravel()); me.polygons.add(len(Q)); me.polygons.foreach_set('loop_start',np.arange(len(Q))*k)
        me.update(calc_edges=True); me.validate()
        col=np.asarray(col,float); col=np.broadcast_to(col,(len(V),3)); at=me.color_attributes.new('Col','FLOAT_COLOR','POINT')
        at.data.foreach_set('color',np.c_[np.clip(col,0,1),np.ones(len(V))].astype(F).ravel())
        me.polygons.foreach_set('use_smooth',np.full(len(me.polygons),bool(smooth)))
        o=bpy.data.objects.new('o',me); me.materials.append(MT[m]); sc.collection.objects.link(o); o.matrix_world=mw; return o
    def gridq(n,m,wrap):
        i,j=np.meshgrid(np.arange(n-1),np.arange(m if wrap else m-1),indexing='ij'); j2=(j+1)%m
        return np.stack([i*m+j,i*m+j2,(i+1)*m+j2,(i+1)*m+j],-1).reshape(-1,4)
    def sweep(P,A,B,m,dark,light=None,seg=24,lobes=0,amp=0,twist=0,face=(0,-1,0),mw=I4,phase=0,pw=.7,tone=None):
        n=len(P);T=nrm(np.gradient(P,axis=0)); N=np.broadcast_to(np.array(face,float),P.shape); S=nrm(np.cross(T,N)); N=nrm(np.cross(S,T))
        A=np.broadcast_to(A,n);B=np.broadcast_to(B,n); th=np.linspace(0,2*np.pi,seg,endpoint=False)[None]; t=np.linspace(0,1,n)[:,None]
        g=np.abs(np.sin(th*lobes/2+phase+twist*t)) if lobes else np.ones((n,seg)); rr=1+amp*(g-.7)
        V=P[:,None]+S[:,None]*(A[:,None]*np.cos(th)*rr)[...,None]+N[:,None]*(B[:,None]*np.sin(th)*rr)[...,None]
        c=np.broadcast_to(dark,V.shape) if light is None else mix(np.asarray(dark),np.asarray(light),np.clip(g**pw,0,1))
        if tone is not None: c=c*tone[:,None,None]
        q=gridq(n,seg,True); return obj(V.reshape(-1,3),q,c.reshape(-1,3),m,mw)
    def lathe(prof,m,col,mw,seg=48,flute=None):
        p=np.array(prof,float); th=np.linspace(0,2*np.pi,seg,endpoint=False); r=p[:,0][:,None]*np.ones((1,seg))
        if flute: r=r*(1+flute[1]*np.cos(th*flute[0])[None]*(r>.02))
        V=np.stack([r*np.cos(th),r*np.sin(th),p[:,1][:,None]*np.ones((1,seg))],-1); c=np.asarray(col,float)
        c=np.broadcast_to(c[:,None] if c.ndim==2 else c,V.shape); return obj(V.reshape(-1,3),gridq(len(p),seg,True)[:,::-1],c.reshape(-1,3),m,mw)
    def ball(c,r,m,col,mw=I4,rot=None,seg=40):
        a=np.linspace(0,np.pi,seg//2+1); L=Matrix.Translation(Vector(c))
        if rot is not None: L=L@rot
        return lathe(np.c_[np.sin(a),-np.cos(a)],m,col,mw@L@Matrix.Diagonal((*r,1)),seg)
    def aim(p,n,spin=0):
        """matrix with +Z along n and +Y as near to up as it can be"""
        z=Vector(n).normalized(); x=Vector((0,0,1)).cross(z)
        if x.length<1e-3: x=Vector((1,0,0))
        x.normalize(); y=z.cross(x); R=Matrix((x,y,z)).transposed().to_4x4(); return Matrix.Translation(Vector(p))@R@Matrix.Rotation(spin,4,'Z')
    def poly(pts,z0,z1,m,col,mw,bev=.012):
        """flat shape with bevelled edge, facing +Z of its matrix; star-shaped about its middle"""
        p=np.array(pts,float); c=p.mean(0); rings=[(1,z0),(1,z1-bev),(1-bev/np.abs(p-c).max()*1.2,z1),(0,z1+.004)]
        V=np.concatenate([np.c_[c+(p-c)*s,np.full(len(p),z)] for s,z in rings]); return obj(V,gridq(4,len(p),True),col,m,mw,smooth=False)
    star=lambda r,k=.5,n=5:[(r*(1 if i%2==0 else k)*math.sin(i*math.pi/n),r*(1 if i%2==0 else k)*math.cos(i*math.pi/n)) for i in range(2*n)][::-1]
    GOLD=hexc('#ffb21e');GOLDL=hexc('#ffd25a');GOLDD=hexc('#b8610a');RED=hexc('#e0102c');REDD=hexc('#8d0a26');BLUE=hexc('#1f3fd0');NAVY=hexc('#101a4a');BLACK=hexc('#0a0d1c');WHITE=hexc('#fffaf0')
    H0=hexc('#3a1606');H1=hexc('#a55016')
    rng=np.random.default_rng(4)
    piv=Matrix.Translation((0,0,-.95)); R=lambda d,a:Matrix.Rotation(math.radians(d),4,a)
    HM=piv@R(M['roll'],'Y')@R(M['yaw'],'Z')@R(M['pitch'],'X')@piv.inverted()
    if M['sweat']: HM=Matrix.Translation((0,0,.07))@HM

    # ---------------- head
    g=Grid((-1.42,-1.62,-1.5),(1.42,1.25,1.5),h); ch=M['cheek']
    d=g.ell((0,.1,.36),(.96,1.0,1.08))
    d=smin(d,g.ell((0,-.12,-.52),(.90,.86,.56)),.38)
    d=smin(d,g.ell((.56,-.42,-.62),(.36,.36,.30),True),.2)              # jowls
    d=smin(d,g.ell((0,-.90,-.84),(.40,.32,.27)),.2)                      # chin
    d=smin(d,g.ell((.55,-.70,-.06+ch*.7),(.34,.32,.27+ch*.35),True),.2)  # cheeks
    d=smin(d,g.cap((.10,-.86,.60),(.58,-.70,.60),.13,.07,True),.22)      # brow ridge
    d=smax(d,-g.ell((.37,-1.02,.30),(.24,.24,.22),True),.16)            # sockets
    d=smin(d,g.cap((0,-.86,.52),(0,-1.12,.10),.10,.17),.14)              # nose bridge
    d=smin(d,g.ell((.70,-.60,.14),(.13,.13,.15),True),.14)
    nose=smin(g.ell((0,-1.20,.02),(.275,.27,.25)),g.ell((.22,-1.05,-.04),(.135,.17,.125),True),.09)
    d=smin(d,nose,.07)
    d=smax(d,-g.ell((.115,-1.17,-.225),(.07,.09,.07),True),.05)          # nostrils
    d=smax(d,-g.cap((.0,-1.25,-.82),(0,-1.23,-.95),.05),.12)            # chin dimple
    d=smax(d,-g.cap((.33,-1.02,-.02),(.60,-.93,-.42),.02,.035,True),.10) # smile lines
    d=smax(d,-g.cap((.30,-1.10,-.70),(-.30,-1.10,-.70),.035),.14)        # under the lip
    ear=g.ell((1.0,.12,.10),(.15,.24,.33),True); ear=smax(ear,-g.ell((1.10,.0,.12),(.09,.15,.22),True),.07); ear=smin(ear,g.cap((1.03,-.02,.18),(1.03,.12,-.04),.045,None,True),.05)
    d=smin(d,ear,.07); d=smin(d,g.cap((0,.1,-.7),(0,.15,-1.6),.62),.15)
    # lids: shells round the eyeballs, opened by two hinged planes for each eye
    E=np.array([.37,-.70,.30]); ER=.29; lidmask=np.full(d.shape,9,F)
    for i,sx in enumerate((-1,1)):
        x,y,z=g.X-sx*E[0],g.Y-E[1],g.Z-E[2]; rr=np.sqrt(x*x+y*y+z*z); ro=math.radians(M['roll_lid'][i]); zz=-x*math.sin(ro)+z*math.cos(ro)
        a,b=math.radians(M['up'][i]),math.radians(M['lo'][i]); up=y*math.sin(a)+zz*math.cos(a); lo=-(y*math.sin(b)+zz*math.cos(b))
        u=smax(rr-(ER+.058),-up,.03); l=smax(rr-(ER+.036),-lo,.03); lid=np.minimum(u,l)
        bag=np.sqrt(x*x+((y+.20)*1)**2+((z+.30)/.6)**2)-.17; d=smin(d,bag*.7,.08)
        d=smax(d,-np.maximum(rr-(ER+.03),y),.03)          # room for the eye
        d=smin(d,smax(lid,y-.05,.05),.035); d=smax(d,-(rr-(ER-.004)),.012); lidmask=np.minimum(lidmask,lid)
    lash=[]
    for i,sx in enumerate((-1,1)):
        a=math.radians(M['up'][i]);ro=math.radians(M['roll_lid'][i]); t=np.linspace(math.radians(24),math.radians(156),70); q=(ER+(.052 if not M['tip']>.2 else .056)); u1=np.cos(t)*q; yy=-np.sin(t)*math.cos(a)*q; zz=np.sin(t)*math.sin(a)*q
        if M.get('arch'):
            el=np.radians(-31+29*np.sin(np.linspace(0,np.pi,70))**.9); q=ER+.060; u1=np.cos(t)*np.cos(el)*q; yy=-np.sin(t)*np.cos(el)*q; zz=np.sin(el)*q
        lash.append(np.stack([sx*E[0]+u1*math.cos(ro)-zz*math.sin(ro),E[1]+yy,E[2]+u1*math.sin(ro)+zz*math.cos(ro)-.004],-1))
    # mouth: cut to an even depth, lips rolled round its edge
    m=M['mouth']; X=(g.X-m['x'])/m['w']; q=np.clip(1-X*X,0,1); c=-.585+m.get('z',0)+m['c']*X*X*1.0+m['skew']*X+m.get('wob',0)*np.sin(X*9.5)
    zu=c+m['hu']*np.sqrt(q);zl=c-m['hl']*np.sqrt(q); d2=np.maximum(np.maximum(g.Z-zu,zl-g.Z)*.92,(np.abs(X)-1)*m['w']); frontm=np.maximum(0,g.Y+.55)
    skin0=d.copy(); lipr=.052*m.get('lip',1)*np.sqrt(np.clip(1.08-X*X,0,1))*(1+.45*(g.Z<c))+.004
    lip=np.sqrt(np.maximum(d2+.0,-.02)**2+(skin0+.0)**2)-lipr+frontm; lip=np.where(np.abs(X)<1.06,lip,9)
    d=smin(d,lip,.045); cav=np.maximum(d2,-(skin0+.17))+frontm; d=smax(d,-cav,.02)
    corner=np.sqrt((np.abs(X)-1.04)**2*m['w']**2+(g.Z-c)**2+(skin0)**2)-.018+frontm; d=smax(d,-corner,.08)
    V,Q=nets(d,g); s=lambda v:g.at(v,V); sig=3.2*.014/h
    cavity=s(ndi.gaussian_filter(d,sig)-d)/.014; x,y,z=V.T; ax=np.abs(x)
    ga=lambda c,r:np.exp(-((ax-c[0])**2+(y-c[1])**2+(z-c[2])**2)/r**2)
    C=np.broadcast_to(hexc('#f4a271'),V.shape).copy(); C=mix(C,hexc('#ffc493'),.55*sst(.2,.9,z)*(y<0)); C=mix(C,hexc('#ec5f46'),.62*ga((.57,-.95,-.04+ch*.6),.27)); C=mix(C,hexc('#e8432f'),.80*ga((0,-1.38,.0),.31))
    C=mix(C,hexc('#e2694b'),.6*ga((1.08,.05,.1),.3)); C=mix(C,hexc('#e58f63'),.25*sst(-.35,-.75,z)*sst(-.2,-.6,y)); C=mix(C,hexc('#e98a62'),.55*sst(.02,-.004,s(lidmask)))
    C=mix(C,hexc('#c5402f')*.8,np.clip(-cavity*1.1,0,.62)); C=mix(C,hexc('#ffd3a6'),np.clip(cavity*.35-.12,0,.3))
    C=mix(C,hexc('#c23c3a'),.8*sst(.018,-.006,s(lip))); C=mix(C,hexc('#3d0612'),sst(-.028,-.055,s(skin0))*(np.abs(s(d2))<.4)*sst(.02,-.005,s(d2))*(y<-.5))
    C=mix(C,hexc('#5a1410'),.75*np.exp(-((ax-.115)**2+(y+1.17)**2+(z+.225)**2)/.075**2))
    obj(V,Q,C,'skin',HM)
    if m['teeth']:
        gap=.0; tw=.145; tx=np.abs(((g.X-m['x'])/tw+.5)%1-.5)*tw          # distance from the middle of each tooth
        t=np.maximum(skin0+.062,d2-.03); t=smax(t,-(skin0+.15),.02); t=t+.013*sst(.050,.0725,tx)+frontm
        if m['teeth']==1: t=smax(t,(zu-.088)-g.Z,.03)
        else: t=t+.020*np.exp(-((g.Z-(-.585+m['c']*X*X))/.013)**2)
        TV,TQ=nets(t,g); tcav=np.clip(-(g.at(ndi.gaussian_filter(t,sig*.7),TV)-g.at(t,TV))/.014,0,1); obj(TV,TQ,mix(np.broadcast_to(hexc('#fffaf0'),TV.shape),hexc('#c9a48c'),np.clip(tcav*1.2-.15,0,.6)),'tooth',HM)
    for L_ in lash: w_=(.034 if M.get('arch') else .024)*np.sin(np.linspace(0,np.pi,70))**.5+.002; sweep(L_,w_,w_*.8,'hair',hexc('#2a0d08'),seg=14,mw=HM)
    # eyes: the pole of the ball points where he looks, so every ring of the iris is crisp
    gx,gz=[math.radians(v) for v in M['gaze']]
    sc_ir=.60 if not M['sweat'] else .50
    for sx in(-1,1):
        n=Vector((math.sin(gx-math.radians(M['yaw'])*.55)*math.cos(gz),-math.cos(gx-math.radians(M['yaw'])*.55)*math.cos(gz),math.sin(gz)))
        a=np.r_[np.linspace(0,sc_ir*1.2,90),np.linspace(sc_ir*1.21,np.pi,60)]; th=np.linspace(0,2*np.pi,160,endpoint=False)
        aa,tt=np.meshgrid(a,th,indexing='ij'); r=aa/sc_ir; V=np.stack([np.sin(aa)*np.cos(tt),np.sin(aa)*np.sin(tt),np.cos(aa)],-1)*ER
        V[...,2]+=.014*np.clip(1-r**2,0,1)
        str_=.5+.5*np.sin(tt*23+3*np.sin(tt*5)); iris=mix(mix(hexc('#0e7fc4'),hexc('#54e0ff'),np.clip(-np.sin(tt)*.65+.35,0,1)),hexc('#0a4a9a'),.45*str_*sst(.4,.9,r))
        c_=mix(np.broadcast_to(hexc('#fbf7f2'),V.shape),hexc('#e8b9a8'),.5*sst(2.0,3.2,r)); c_=mix(c_,hexc('#081236'),sst(1.045,1.01,r)); c_=mix(c_,iris,sst(.90,.80,r)); c_=mix(c_,hexc('#04060f'),sst(.56,.51,r))
        em=aim((sx*E[0],E[1],E[2]),n); obj(V.reshape(-1,3),gridq(len(a),160,True),c_.reshape(-1,3),'eye',HM@em)
        for (ox,oy,rad) in ((-.36,.40,.062),(.34,-.36,.028)):
            v=Vector((ox*sc_ir,oy*sc_ir,1)).normalized(); 
            ball(v*(ER+.004),(rad,rad,.010),'glow',WHITE,HM@em,rot=v.to_track_quat('Z','Y').to_matrix().to_4x4(),seg=28)
    # ---------------- hair: every tuft is a bundle of tapered, grooved locks
    def bundle(P,Rw,n=7,depth=.62,mw=HM,seed=0,seg=40,lob=9,face=(0,-1,0),fly=.0,c0=H0,c1=H1,nn=170,ragged=.25):
        r=np.random.default_rng(seed); P=spline(P,nn); Rr=make_interp_spline(np.linspace(0,1,len(Rw)),Rw,k=2)(np.linspace(0,1,nn)); t=np.linspace(0,1,nn); Rr=np.maximum(Rr*np.sqrt(np.clip(t/.07,0,1)),.004)
        T=nrm(np.gradient(P,axis=0)); N=np.broadcast_to(np.array(face,float),P.shape); S=nrm(np.cross(T,N)); N=nrm(np.cross(S,T))
        core=.80; sweep(P,Rr*core,Rr*core*depth*1.15,'hair',c0*.8,c1*.55,seg=64,lobes=26,amp=.10,mw=mw,face=face)
        for i,u in enumerate(np.linspace(-.92,.92,n)):
            e=1-ragged*r.random()*(abs(u)>.3); L=max(12,int(nn*e)); a=r.random()*6; wob=.10*np.sin(t*7+a)
            Q_=P+S*((u+wob*.6)*Rr*.74)[:,None]+N*((math.sqrt(max(0,1-u*u*.9))*.72+.06*math.sin(i*2.4))*Rr*depth)[:,None]
            Q_=Q_[:L]; tt=np.linspace(0,1,L); w=Rr[:L]*(1.55/n+.10)*1.15*np.clip((1-tt)/.16 if e<.995 else 1,0,1)**.6*np.clip(tt/.05+.05,0,1); w=np.maximum(w,.002)
            v=.86+.30*r.random(); sweep(Q_,w,w*.9,'hair',c0*1.0,c1*v,seg=seg,lobes=lob,amp=.16,twist=1.3*(r.random()-.5),phase=a,mw=mw,face=face,tone=.82+.35*np.sin(np.pi*tt)**2)
    tp=M['tip']; dr=M['drop']
    for sx in(-1,1):
        k=1.0 if sx>0 else 1.0
        if not dr: Pm=[(.03,-1.25,-.27),(.24,-1.24,-.265),(.52,-1.17,-.36),(.82,-1.02,-.32),(1.05,-.90,-.13+tp*.4),(1.14,-.86,.08+tp),(1.05,-.87,.21+tp),(.94,-.88,.15+tp),(.96,-.885,.07+tp)]
        else: Pm=[(.03,-1.25,-.25),(.24,-1.24,-.24),(.50,-1.17,-.33),(.74,-1.05,-.46),(.92,-.96,-.62),(1.04,-.92,-.73),(1.14,-.91,-.70),(1.12,-.915,-.62)]
        Pm=[(sx*(a-.03),b,c_+M.get('mz',0)) for a,b,c_ in Pm]; bundle(Pm,[.05,.17,.20,.175,.115,.075,.055,.045,.025] if not dr else [.05,.17,.19,.155,.10,.065,.05,.025],n=8,seed=3+sx,lob=9,ragged=.12)
        # eyebrow: inner, middle and outer heights
        i=0 if sx<0 else 1; zi,zm,zo,_=M['brow'][i]; zb=lambda v:v-.0
        Pb=[(.10,zi),(.24,(zi*.45+zm*.55)),(.44,zm),(.66,zo*.6+zm*.4),(.80,zo-.05)]
        PB=[(sx*a,-1.03+.42*max(0,a-.12)**1.6,b-.03) for a,b in Pb]; bundle(PB,[.10,.135,.125,.085,.015],n=6,seed=20+sx,nn=90,seg=28,lob=7,depth=.6,ragged=.35,c0=H0*.75,c1=H1*.72)
        for j in range(4): bundle([(sx*(.74+.03*j),-.44+.12*j,1.10),(sx*(.955+.015*j),-.52+.13*j,.62),(sx*(.955+.015*j),-.55+.13*j,.36-.05*j),(sx*(.93+.015*j),-.57+.13*j,.20-.07*j)],[.08,.10,.085,.012],c0=H0*.75,c1=H1*.55,n=3,seed=40+j,nn=60,seg=20,lob=7,face=(sx,-.4,0),depth=.6)
        for j in range(5): bundle([(sx*(.76-.05*j),.34+.12*j,1.05),(sx*(.93-.06*j),.42+.12*j,.50),(sx*(.93-.06*j),.44+.12*j,.05),(sx*(.90-.06*j),.42+.12*j,-.20)],[.10,.13,.11,.015],c0=H0*.75,c1=H1*.55,n=3,seed=60+j,nn=60,seg=20,lob=7,face=(sx,-.3,0),depth=.6)

    # ---------------- cap
    cx,cy,cz=M['cap']; CP=Matrix.Translation((-.03*(cz<-5),.05,.99+.03*(cz<-5))); CM=HM@CP@R(cz,'Y')@R(-10+cx,'X')@R(cy,'Z')
    prof=np.array([(.955,.30),(.975,.33),(1.06,.38),(1.20,.49),(1.325,.62),(1.375,.72),(1.36,.79),(1.26,.85),(1.0,.875),(.6,.86),(.25,.85),(.0,.85)])
    sp=make_interp_spline(np.linspace(0,1,len(prof)),prof,k=2)(np.linspace(0,1,150)); sp[:,1]=.30+(sp[:,1]-.30)*.80; nf=480; ph=np.linspace(0,2*np.pi,nf,endpoint=False); fr=np.cos(ph)
    side=np.exp(-((np.linspace(0,1,150)-.25)/.17)**2)[:,None]; seam=np.minimum.reduce([np.abs((ph-a+np.pi)%(2*np.pi)-np.pi) for a in np.arange(8)*np.pi/4+np.pi/8]); lift=sst(.3,.66,sp[:,1])[:,None]*(.115*fr+.05*fr**2-.03)
    fold=side*(.016*np.sin(ph*11+2*np.sin(ph*3))+.012*np.sin(ph*17+1.3)); gs=np.exp(-(seam/.017)**2)*sst(.01,.06,np.linspace(0,1,150))[:,None]*(sp[:,0]>.12)[:,None]; stitch=np.exp(-((seam-.045)/.008)**2)*(np.sin(np.linspace(0,1,150)*230)>0)[:,None]*(sp[:,0]>.3)[:,None]*sst(.02,.05,np.linspace(0,1,150))[:,None]
    r_=sp[:,:1]*(1+fold-.018*gs); V=np.stack([r_*np.sin(ph),-r_*1.04*np.cos(ph),sp[:,1:]+lift-.012*gs*(sp[:,1:]>.70)],-1)
    c_=mix(np.broadcast_to(BLUE,V.shape),hexc('#0a1566'),np.clip(.8*gs+.0,0,1)); c_=mix(c_,hexc('#6c8cff'),.75*np.clip(stitch,0,1)); c_=mix(c_,hexc('#10238c'),np.clip(-fold*18,0,.5)); obj(V.reshape(-1,3),gridq(150,nf,True)[:,::-1],c_.reshape(-1,3),'velvet',CM)
    ringp=lambda r,z,n=300:np.stack([r*np.sin(np.linspace(0,2*np.pi,n)),-r*1.04*np.cos(np.linspace(0,2*np.pi,n)),z*np.ones(n)],-1)
    k=np.argmin(np.abs(sp[:,1]-.636)*(sp[:,0]>1.3)+9*(sp[:,0]<=1.3)); pp=ringp(sp[k,0]+.004,sp[k,1]); aa=np.linspace(0,2*np.pi,300); pp[:,2]+=lift[k,0]*0+sst(.3,.66,sp[k,1])*(.115*np.cos(aa)+.05*np.cos(aa)**2-.03); sweep(pp,.026,.026,'gold',GOLD,seg=14,face=(0,0,1),mw=CM)
    band=np.array([(.935,-.03),(.955,.0),(.96,.15),(.962,.30),(.95,.33)]); lb=[]
    V=np.stack([band[:,:1]*np.sin(ph),-band[:,:1]*1.04*np.cos(ph),np.broadcast_to(band[:,1:],(5,nf))],-1); obj(V.reshape(-1,3),gridq(5,nf,True)[:,::-1],hexc('#0d1330'),'velvet',CM)
    for z_,rr_ in((.31,.034),(.03,.022)): sweep(ringp(.968,z_,700),rr_,rr_,'gold',GOLDD,GOLDL,seg=16,lobes=3,amp=.35,twist=150,face=(0,0,1),mw=CM)
    # visor
    vm=math.radians(68); vph=np.linspace(-vm,vm,121); vs=np.linspace(0,1,40)
    def visor(p,s_): L=.47*np.clip(np.cos(p*np.pi/2/vm),0,1)**.62; r=.95+L*s_*.92; return np.stack([r*np.sin(p),-r*1.04*np.cos(p),.03-.05*s_-L*s_*.36-.22*(L*s_)**2-.05*np.sin(p)**2*s_],-1)
    A_,B_=np.meshgrid(vs,vph,indexing='ij'); Vt=visor(B_,A_); Vb=Vt-np.array([0,0,.035]); n1=Vt.shape[0]*Vt.shape[1]; qv=gridq(40,121,False)
    obj(np.r_[Vt.reshape(-1,3),Vb.reshape(-1,3)],np.r_[qv,qv[:,::-1]+n1],BLACK,'gloss',CM)
    rim=visor(vph,np.ones(121)); sweep(rim-np.array([0,0,.015]),.032,.034,'gold',GOLD,seg=16,face=(0,0,1),mw=CM)
    def leaf(p,dirv,n,L,W):
        z=Vector(n).normalized(); y=Vector(dirv).normalized(); x=y.cross(z).normalized(); y=z.cross(x); return Matrix.Translation(Vector(p))@Matrix((x,y,z)).transposed().to_4x4()@Matrix.Diagonal((W,L,.026,1))
    a_=np.linspace(0,np.pi,24); lp=np.c_[np.sin(a_),-np.cos(a_)]
    for sx in(-1,1):
        for j in range(6):
            p0=sx*(.13+j*.155); 
            for rw,off in((.40,.62),(.74,-.62)):
                p=visor(np.array([p0]),np.array([rw]))[0]; p2=visor(np.array([p0+sx*.03]),np.array([rw]))[0]; p3=visor(np.array([p0]),np.array([rw+.05]))[0]
                t1=nrm(p2-p);t2=nrm(p3-p); nn_=np.cross(t1,t2); nn_*=np.sign(nn_[2]); dv=t1*math.cos(off)-t2*math.sin(off); sz=1-.07*j
                lathe(lp,'gold',GOLDL,CM@leaf(p+nn_*.008,dv,nn_,.088*sz,.042*sz),20)
    # chin cord and its buttons
    cp=np.linspace(-1.12,1.12,260); sag=.10-.045*np.cos(cp*1.3); cord=np.stack([1.0*np.sin(cp),-1.0*1.04*np.cos(cp),sag+.02],-1); sweep(cord,.045,.04,'gold',GOLDD,GOLDL,seg=20,lobes=4,amp=.32,twist=60,face=(0,0,1),mw=CM)
    but=[(0,.05),(.4,.05),(.62,.04),(.74,.02),(.82,.045),(.94,.045),(1.0,.01),(1.0,-.04)][::-1]
    def button(p,n,r,mw=I4): L=aim(p,n)@Matrix.Diagonal((r,r,r*2.2,1)); lathe(but,'gold',GOLD,mw@L,36); poly(star(.5),.0,.10,'gold',GOLDL,mw@L,.02)
    for sx in(-1,1): button((sx*.93,-.44,.13),(sx,-.5,0),.085,CM)
    # badge: a winged dustbin on a gold sunburst
    BM=CM@aim((0,-1.33,.44),(0,-1,-.16))@Matrix.Diagonal((1.45,1.45,1.3,1))
    for sx in(-1,1):
        for j in range(5):
            an=math.radians(8+j*17); L=.33-.035*j; v=Vector((sx*math.cos(an),math.sin(an)*.9,0)); ball((v.x*(L*.62+.07),v.y*(L*.62)+.0,.012+.007*j),(L*.52,.045,.026),'gold',GOLDL if j%2 else GOLD,BM,rot=Matrix.Rotation(math.atan2(v.y,v.x),4,'Z'),seg=20)
    lathe([(0,-.2),(.13,-.2),(.175,.0),(.182,.03),(.165,.055),(.150,.045),(.148,.03),(0,.03)][::-1][::-1],'gold',GOLD,BM,48); lathe([(.148,.034),(0,.04)],'enamel',hexc('#b80c2a'),BM,48)
    BB=BM@Matrix.Translation((0,-.02,.07))@R(-90,'X')
    lathe([(0,-.10),(.062,-.10),(.070,-.09),(.088,.055),(.088,.06)],'silver',hexc('#dfe8f5'),BB,48,flute=(12,.045)); lathe([(.10,.055),(.104,.075),(.088,.09),(.04,.105),(0,.108)],'silver',hexc('#f2f6ff'),BB,40); ball((0,0,.115),(.03,.012,.018),'silver',WHITE,BB,seg=16)

    # ---------------- coat
    BO=Matrix.Translation((0,0,M['body'])); hb=max(.016,h*1.25); b=Grid((-1.98,-1.35,-2.75),(1.98,1.0,-.85),hb)
    f=b.ell((0,.02,-2.15),(1.36,.98,.98)); f=smin(f,b.cap((.55,.12,-1.42),(1.22,.10,-1.56),.36,.33,True),.3); f=smin(f,b.ell((.55,-.45,-1.95),(.60,.42,.50),True),.25)
    arm=b.cap((1.36,.05,-1.62),(1.50,-.02,-2.9),.33,.31,True); arm=arm+.019*np.sin(b.Z*13+b.AX*7+b.Y*4)*sst(-1.6,-2.0,b.Z); f=smin(f,arm,.07)
    f=f+.010*np.sin(b.Z*9-b.AX*11)*sst(.75,1.15,b.AX)
    pw=.50+.20*sst(-2.5,-1.35,b.Z)+.0*b.Z; panel=(b.AX-pw)*.9; f=smin(f,np.maximum(smax(f-.035,panel,.03),b.Y),.015); f=smax(f,-np.maximum(np.abs(b.X)-.006,-(f+.02)),.02)
    V,Q=nets(f,b); cv=b.at(ndi.gaussian_filter(f,2.6)-f,V)/.016; C=mix(np.broadcast_to(RED,V.shape),REDD,np.clip(-cv*.9,0,.75)); C=mix(C,hexc('#ff4a4a'),np.clip(cv*.4-.1,0,.35)); obj(V,Q,C,'cloth',BO)
    fs=ndi.gaussian_filter(f,1.2)
    zz=np.linspace(-1.22,-2.7,140)
    for sx in(-1,1):
        p,n=b.front(fs,sx*(.50+.20*sst(-2.5,-1.45,zz)-.16*sst(-1.5,-1.22,zz)),zz,.012); sweep(p,.024,.024,'gold',GOLD,seg=12,mw=BO)
    # collar
    cn=200; ca=np.linspace(0,2*np.pi,cn,endpoint=False); cr=[(.70,-1.50),(.735,-1.42),(.745,-1.22),(.79,-1.02),(.775,-.985),(.73,-1.0),(.70,-1.2)]
    V=np.stack([np.stack([r*np.sin(ca)*1.04,.06-r*np.cos(ca),z-.10*np.cos(ca)*sst(-1.5,-1.1,z)-.02],-1) for r,z in cr]); obj(V.reshape(-1,3),gridq(7,cn,True)[:,::-1],hexc('#14247e'),'velvet',BO)
    for i,rad in((4,.032),(1,.026)): P_=V[i].copy(); P_=np.r_[P_,P_[:2]]; sweep(P_+np.array([0,0,.01]),rad,rad,'gold',GOLDD if i==1 else GOLD,GOLDL if i==1 else None,seg=14,lobes=3 if i==1 else 0,amp=.3,twist=90,face=(0,0,1),mw=BO)
    for sx in(-1,1): button((sx*.36,-.655,-1.20),(sx*.42,-1,.05),.075,BO)
    # sash, from his right shoulder across to the left hip
    u=np.linspace(0,1,120); w=np.linspace(-1,1,31); cxs=-1.02+1.95*u; czs=-1.28-1.35*u; dx,dz=1.35/2.372,1.95/2.372
    UU,WW=np.meshgrid(u,w,indexing='ij'); sx_=(-1.02+1.95*UU)+WW*.185*dx; sz_=np.minimum((-1.28-1.35*UU)+WW*.185*dz,-1.27); p,n=b.front(ndi.gaussian_filter(f,3),sx_.ravel(),sz_.ravel(),0); lf=.05*np.sqrt(np.clip(1-WW.ravel()**4,0,1))+.006+.007*np.sin(WW.ravel()*9+UU.ravel()*4)
    c_=mix(np.broadcast_to(hexc('#2b55f0'),p.shape),WHITE,(np.abs(WW.ravel())<.16)*.95); c_=mix(c_,hexc('#ffb21e'),(np.abs(WW.ravel())>.80)*1.0); obj(p+n*lf[:,None],gridq(120,31,False),c_,'velvet',BO)
    # buttons
    for sx in(-1,1):
        for z_ in(-1.60,-1.92,-2.24):
            if sx<0 and z_<-1.5 and z_>-2.0 and False: continue
            p,n=b.front(fs,sx*.33,z_,.05 if sx<0 else .0105); button(p[0],n[0],.088,BO)
    # epaulettes with fringe
    for sx in(-1,1):
        EM=BO@Matrix.Translation((sx*1.30,-.05,-1.205))@R(sx*13,'Y'); 
        th=np.linspace(0,2*np.pi,80,endpoint=False); sup=lambda a,b_,e:np.stack([a*np.sign(np.cos(th))*np.abs(np.cos(th))**e,b_*np.sign(np.sin(th))*np.abs(np.sin(th))**e],-1)
        rings=[(1,-.06),(1.02,0),(1.0,.05),(.93,.075),(.80,.078),(.77,.055),(.0,.07)]; o_=sup(.42,.36,.62); V=np.concatenate([np.c_[o_*s_,np.full(80,z_)] for s_,z_ in rings]); cc=np.repeat(np.array([GOLD,GOLD,GOLDL,GOLDL,GOLD,GOLDD,GOLD]),80,0); obj(V,gridq(7,80,True),cc,'gold',EM)
        for q_ in np.linspace(-.22,.22,1): pass
        poly(star(.17),0,.05,'enamel',hexc('#d61738'),EM@Matrix.Translation((0,-.02,.07)),.02)
        # fat crescent, then the hanging fringe
        fa=np.linspace(-2.05,.75,90) if sx>0 else np.linspace(-np.pi-.75,-np.pi+2.05,90); arc=np.stack([.44*np.cos(fa),.38*np.sin(fa),np.full(90,-.02)],-1); sweep(arc,.052,.052,'gold',GOLDD,GOLDL,seg=18,lobes=3,amp=.3,twist=50,face=(0,0,1),mw=EM)
        nfr=27
        for j,a in enumerate(np.linspace(fa[0]+.05,fa[-1]-.05,nfr)):
            L=.30+.02*math.sin(j*2.1); t=np.linspace(0,1,26); P_=np.stack([.445*math.cos(a)*(1+.13*np.sin(t*2.2)),.385*math.sin(a)*(1+.13*np.sin(t*2.2)),-.03-L*t],-1)
            sweep(P_,np.r_[np.full(23,.030),.027,.018,.002],np.r_[np.full(23,.030),.027,.018,.002],'gold',GOLDD,GOLDL,seg=12,lobes=2,amp=.35,twist=16,face=(math.cos(a),math.sin(a),0),mw=EM@R(-sx*13,'Y'))
    # aiguillette: two braided cords looping from the shoulder to the front button
    for (zmid,xm,rad) in((-1.98,-.86,.036),(-1.80,-.74,.034)):
        q_=spline([(-1.06,-1.42),(xm-.16,zmid+.12),(xm+.10,zmid),(-.50,-1.76),(-.33,-1.60)],160); p,n=b.front(ndi.gaussian_filter(f,2),q_[:,0],q_[:,1],.075); sweep(p,rad,rad,'gold',GOLDD,GOLDL,seg=16,lobes=3,amp=.34,twist=48,mw=BO)
    # medals
    def ribbon(M_,cols,w=.115,h_=.23):
        n=len(cols)*6; xs=np.linspace(-w,w,n+1); xs=np.repeat(xs,2)[1:-1]; cc=np.repeat(np.array([hexc(c) for c in cols]),12,0); V=[];C_=[]
        for z_,yy in((h_*.5,.0),(h_*.5,.03),(-h_*.32,.036),(-h_*.5,.03),(-h_*.5,0)): V.append(np.c_[xs,np.full(len(xs),z_),np.full(len(xs),yy)]);C_.append(cc)
        obj(np.concatenate(V),gridq(5,len(xs),False),np.concatenate(C_),'cloth',M_,smooth=False); 
        lathe(np.c_[np.sin(a_),-np.cos(a_)],'gold',GOLD,M_@Matrix.Translation((0,h_*.5,.025))@Matrix.Diagonal((w*1.18,.03,.03,1)),20)
    def medal(x,z,cols,kind,tilt):
        p,n=b.front(ndi.gaussian_filter(f,4),x,z,.03); n=nrm(n[0]*np.array([.75,1,.35])); A=BO@aim(p[0],n)@Matrix.Rotation(tilt,4,'Z'); A=A@Matrix.Scale(1.18,4); ribbon(A,cols); D=A@Matrix.Translation((0,-.255,.045))
        disc=lambda r,m_,co:lathe([(0,-.02),(r,-.02),(r*1.04,.01),(r,.03),(r*.86,.032),(r*.82,.014),(0,.014)],m_,co,D,48)
        if kind=='star': poly(star(.185,.56,8),-.01,.03,'gold',GOLD,D); lathe([(0,.0),(.105,.0),(.108,.045),(.09,.05),(0,.05)],'enamel',hexc('#d61738'),D,40); poly(star(.075),.04,.075,'gold',GOLDL,D)
        if kind=='loo':
            disc(.155,'gold',GOLD); w_=hexc('#ffffff'); T_=D@Matrix.Translation((0,-.01,.02))
            poly([(-.055,.02),(.055,.02),(.055,.105),(-.055,.105)],0,.045,'tooth',w_,T_@Matrix.Translation((-.0,.0,0))); ball((0,-.01,.045),(.075,.042,.05),'tooth',w_,T_,seg=28); ball((0,.004,.075),(.048,.022,.03),'enamel',hexc('#35b6ff'),T_,seg=24); lathe([(.045,0),(.034,.03),(.052,.075)][::-1],'tooth',w_,T_@Matrix.Translation((0,-.10,.035))@R(-90,'X'),24)
        if kind=='bin':
            poly(star(.17,.86,12),-.01,.03,'silver',hexc('#e6edf8'),D); lathe([(0,.03),(.115,.03),(.118,.045),(0,.05)],'enamel',hexc('#18a05a'),D,40); T_=D@Matrix.Translation((0,-.01,.075))@R(-90,'X')
            lathe([(0,-.07),(.045,-.07),(.062,.035)],'gold',GOLDL,T_,36,flute=(10,.05)); lathe([(.072,.035),(.074,.05),(.05,.066),(0,.07)],'gold',GOLDL,T_,30); ball((0,0,.078),(.02,.01,.012),'gold',GOLD,T_,seg=12)
    medal(.62,-1.62,['#ffffff','#e01030','#ffffff'],'loo',.05); medal(.93,-1.60,['#ffcf2e','#2b55f0','#ffcf2e'],'star',0); medal(1.22,-1.68,['#22c56b','#ffffff','#7a3cf0'],'bin',-.06)
    # sweat drop
    if M['sweat']:
        a=np.linspace(0,1,40); r=.135*np.sin(np.pi*a**.62)**1.0*(1-.35*a); z_=-.135+a*.42
        prf=np.c_[np.maximum(r,0),z_]; prf[0,0]=prf[-1,0]=0; W=HM@Matrix.Translation((-.90,-.87,.36))@R(-10,'Y')@Matrix.Scale(1.3,4); lathe(prf,'drop',hexc('#58cfff'),W,48); ball((-.045,-.105,.02),(.022,.012,.045),'glow',WHITE,W,rot=R(12,'Y'),seg=20)

    # ---------------- light and camera
    def light(loc,tgt,e,col,sz): 
        L=bpy.data.lights.new('l','AREA'); L.energy=e; L.color=col; L.size=sz; o=bpy.data.objects.new('l',L); sc.collection.objects.link(o); o.location=loc; o.rotation_euler=(Vector(tgt)-Vector(loc)).to_track_quat('-Z','Y').to_euler(); return o
    light((-3.6,-6.2,3.0),(0,-.3,.1),520,(1,.91,.78),1.8); light((3.6,-7,.3),(0,0,-.1),190,(1,.86,.84),4); light((-.5,-6,-2.6),(0,0,-.1),90,(1,.74,.62),4)
    light((-4.0,3.0,1.8),(-.3,0,-.1),270,(.20,.68,1),2.0); light((3.9,3.7,1.6),(.3,0,-.1),500,(.50,.32,1),2.2); light((0,3,5),(0,0,1),160,(.5,.6,1),3)
    w=bpy.data.worlds.new('w'); sc.world=w; w.use_nodes=True; nt=w.node_tree; bg=nt.nodes['Background']; tc=nt.nodes.new('ShaderNodeTexCoord'); sepx=nt.nodes.new('ShaderNodeSeparateXYZ'); mr=nt.nodes.new('ShaderNodeMapRange'); mr.inputs[1].default_value=-1; rp=nt.nodes.new('ShaderNodeValToRGB')
    rp.color_ramp.elements[0].color=(.10,.04,.08,1); rp.color_ramp.elements[1].color=(.75,.85,1,1); e=rp.color_ramp.elements.new(.5); e.color=(.26,.24,.42,1); nt.links.new(tc.outputs['Generated'],sepx.inputs[0]); nt.links.new(sepx.outputs[2],mr.inputs[0]); nt.links.new(mr.outputs[0],rp.inputs[0]); nt.links.new(rp.outputs[0],bg.inputs[0]); bg.inputs[1].default_value=.55
    cam=bpy.data.cameras.new('c'); co=bpy.data.objects.new('c',cam); sc.collection.objects.link(co); sc.camera=co; co.location=(0,-14.6,.10); co.rotation_euler=(math.pi/2,0,0); cam.lens=36*14/4.64; cam.clip_end=100
    p=bpy.context.preferences.addons['cycles'].preferences; p.compute_device_type='CUDA'; p.get_devices()
    for dv in p.devices: dv.use=dv.type=='CUDA'
    sc.render.engine='CYCLES'; sc.cycles.device='GPU'; sc.cycles.samples=samples; sc.cycles.use_denoising=True; sc.render.resolution_x=sc.render.resolution_y=size; sc.render.film_transparent=True; sc.view_settings.view_transform='Standard'; sc.cycles.sample_clamp_indirect=6
    raw=out[:-4]+'_raw.png'; sc.render.filepath=raw; sc.render.image_settings.color_mode='RGBA'; sc.render.image_settings.color_depth='8'; bpy.ops.render.render(write_still=True); finish(raw,out); os.remove(raw)

def finish(raw,out,size=1024):
    im=np.asarray(Image.open(raw).convert('RGBA')).astype(float)/255; n=im.shape[0]; w=12*n/1024
    c=im[...,:3]; l=(c@np.array([.3,.59,.11]))[...,None]; c=np.clip(l+(c-l)*1.12,0,1); c=c*.72+.28*(c*c*(3-2*c)); im=np.dstack([c,im[...,3]])
    pad=np.pad(im,((0,60),(0,0),(0,0)),mode='edge'); a=pad[...,3]
    lab,k=ndi.label(a>.5); big=np.argmax(np.bincount(lab.ravel())[1:])+1 if k else 0
    solid=ndi.binary_fill_holes(a>.5); up=4 if n<800 else 2
    A=np.asarray(Image.fromarray((np.where(solid,np.maximum(a,ndi.binary_erosion(solid)),a)*255).astype(np.uint8)).resize((n*up,(n+60)*up),Image.LANCZOS)).astype(float)/255
    dist=ndi.distance_transform_edt(A<.5); dist=ndi.gaussian_filter(dist,1.5*up); o=np.clip((w*up-dist)/up+.5,0,1); o=np.asarray(Image.fromarray((o*255).astype(np.uint8)).resize((n,n+60),Image.BOX)).astype(float)/255
    ink=np.array([0x14,0x1a,0x30])/255.; rgb=pad[...,:3]; aa=a+(1-a)*o; col=(rgb*a[...,None]+ink*((1-a)*o)[...,None])/np.maximum(aa,1e-6)[...,None]
    r=np.dstack([np.clip(col,0,1),aa])[:n]; img=Image.fromarray((r*255+.5).astype(np.uint8),'RGBA')
    if n!=size: pm=np.asarray(img).astype(F)/255; pm[...,:3]*=pm[...,3:]; ch=[np.asarray(Image.fromarray(pm[...,i]).resize((size,size),Image.LANCZOS)) for i in range(4)]; al=np.clip(ch[3],0,1); r=np.dstack([np.clip(c/np.maximum(al,1e-4),0,1) for c in ch[:3]]+[al]); img=Image.fromarray((r*255+.5).astype(np.uint8),'RGBA')
    img.save(out)
if __name__=='__main__':
    a=sys.argv[1:]
    build(a[0],int(a[1]) if len(a)>1 else 1024,int(a[2]) if len(a)>2 else 256,a[3] if len(a)>3 else f'{HERE}/{a[0]}.png',float(a[4]) if len(a)>4 else .0105)
