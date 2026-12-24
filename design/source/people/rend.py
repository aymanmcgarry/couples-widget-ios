import numpy as np, body as B
from numba import njit
from PIL import Image, ImageFilter
from scipy import ndimage as nd
KEEP={'body','helper-tights','helper-skirt','helper-hair'}
JB=[B.names[i] for i in B.WM.argmax(1)]
import collections
def tris(items):
    T=[]
    for f in items:
        for k in range(1,len(f)-1): T.append((f[0],f[k],f[k+1]))
    return np.array(T)
FS={g:tris([f for gg,f in B.F if gg==g]) for g in KEEP}
@njit
def raster(P,N,T,c0,c1,CUT,SEL,W,H,Z,I,NB):
    for t in range(len(T)):
        a,b,c=T[t]
        x0,y0,z0=P[a];x1,y1,z1=P[b];x2,y2,z2=P[c]
        d=(x1-x0)*(y2-y0)-(x2-x0)*(y1-y0)
        if abs(d)<1e-9: continue
        for y in range(max(0,int(min(y0,y1,y2))),min(H,int(max(y0,y1,y2))+2)):
            for x in range(max(0,int(min(x0,x1,x2))),min(W,int(max(x0,x1,x2))+2)):
                w1=((x-x0)*(y2-y0)-(x2-x0)*(y-y0))/d
                w2=((x1-x0)*(y-y0)-(x-x0)*(y1-y0))/d
                w0=1-w1-w2
                if w0<-1e-6 or w1<-1e-6 or w2<-1e-6: continue
                if w0*CUT[t,0]+w1*CUT[t,1]+w2*CUT[t,2]<0: continue
                z=w0*z0+w1*z1+w2*z2
                if z<Z[y,x]:
                    Z[y,x]=z
                    I[y,x]=c0 if w0*SEL[t,0]+w1*SEL[t,1]+w2*SEL[t,2]>0 else c1
                    for k in range(3): NB[y,x,k]=w0*N[a,k]+w1*N[b,k]+w2*N[c,k]
def normals(v,T):
    n=np.zeros_like(v);fn=np.cross(v[T[:,1]]-v[T[:,0]],v[T[:,2]]-v[T[:,0]])
    for k in range(3): np.add.at(n,T[:,k],fn)
    return n/np.maximum(np.linalg.norm(n,axis=1,keepdims=True),1e-9)
from scipy.spatial import ConvexHull
HB=np.array([j=='head' or j=='neck_01' for j in JB])
ARM=np.array([j.startswith(('lowerarm','upperarm','hand')) for j in JB])
def layers(v,st,sex):
    """yield (verts,tris,c0,c1,CUT,SEL) with cuts measured on the rest body"""
    r=B.SH[sex];X=np.abs(r[:,0]);Y=r[:,1];Zr=r[:,2];top=r[:13380,1].max();k=top/9.61
    one=np.ones(3)
    T=FS['body'];foot=np.array([JB[t[0]].startswith(('foot','ball')) for t in T])
    yb=r[:13380,1].min()
    hy=yb+1.05
    T1=T[~(foot&(Y[T].max(1)<hy))]
    n=normals(v,T)
    yield v,T1,1,1,np.ones(T1.shape),np.ones(T1.shape),n
    for s in('l','r'):
        m=np.array([j in('foot_'+s,'ball_'+s) for j in JB])&(Y<yb+.95);m[13380:]=False
        p=v[m];q=p+(p-p.mean(0))*.10
        hu=ConvexHull(q);t=hu.simplices.copy();c=q.mean(0)
        # orient
        fn=np.cross(q[t[:,1]]-q[t[:,0]],q[t[:,2]]-q[t[:,0]]);f=((q[t].mean(1)-c)*fn).sum(1)<0;t[f]=t[f][:,::-1]
        sole=np.where(True,1,1)
        yield q,t,4,4,np.ones(t.shape),np.ones(t.shape),normals(q,t)
    # scalp cap
    T=FS['body'];hd=np.array([JB[t[0]]=='head' for t in T]);T=T[hd]
    hl=st.get('hairline',1.0)
    # keep = above a line that runs from forehead to nape
    f=(Y-(8.35*k))-np.where(Zr>.55,(Zr-.55)*1.05,(Zr-.55)*.9)*hl
    f=np.where(X>.78,np.minimum(f,np.maximum(Y-8.95*k,-.15-Zr)),f)
    f=np.where((X>.45)&(Y<8.5*k)&(Zr>-.45),-1,f)
    if st.get('hairst')!='bald':
        g=v+n*st.get('hairvol',.2)
        yield g,T,5,5,f[T],np.ones(T.shape),normals(g,T)
    hs=st.get('hairst','long')
    if hs=='long':
        T=FS['helper-hair'];cut=np.minimum(.05-Zr,Y-st.get('hairlen',5.3))
        yield v+normals(v,T)*.05,T,5,5,cut[T],np.ones(T.shape),normals(v,T)
    if hs in('bun','pony'):
        hv=np.array([j=='head' for j in JB]);hv[13380:]=False
        # rigid transform of the head
        A=r[hv];Bm=v[hv];ca,cb=A.mean(0),Bm.mean(0);U,_,Vt=np.linalg.svd((A-ca).T@(Bm-cb));Rm=(U@Vt).T
        th,ph=np.meshgrid(np.linspace(0,np.pi,13),np.linspace(0,2*np.pi,20));S=np.stack([np.sin(th)*np.cos(ph),np.cos(th),np.sin(th)*np.sin(ph)],-1).reshape(-1,3)
        ctr,rad=((0,9.55*k,-.85),(.52,.46,.5)) if hs=='bun' else ((0,7.75*k,-1.35),(.34,1.25,.36))
        q=((S*np.array(rad)+np.array(ctr))-ca)@Rm.T+cb;t=[]
        for a in range(19):
            for b in range(12):
                i=a*13+b;t+=[(i,i+1,i+13),(i+1,i+14,i+13)]
        t=np.array(t);nn=normals(q,t);c=q.mean(0)
        if ((q-c)*nn).sum()<0: t=t[:,::-1];nn=-nn
        yield q,t,5,5,np.ones(t.shape),np.ones(t.shape),nn
    # clothes
    T=FS['helper-tights'];arm=ARM[T].any(1)&(X[T].max(1)>1.75)
    wst=st.get('waist',2.0);n2=normals(v,T)
    fl=np.clip((1.0-Y)/8,0,1);g=v+n2*(np.where(Y>wst,.14,.12+fl*st.get('flare',.25)))[:,None]
    sl=st.get('sl',3.0)
    cut=np.where(arm[:,None],sl-X[T],np.minimum((np.sqrt((X/st.get('nw',1.2))**2+((Y-6.75*k)/st.get('nd',1.15))**2)-1)[T],Y[T]-st.get('hem',-6.6)))
    sel=np.where(arm[:,None],1,Y[T]-wst)
    if st.get('skirt'):
        cut=np.where(arm[:,None],cut,np.minimum(cut,Y[T]-1.2))
        yield g,T,2,3 if not st.get('dress') else 2,cut,sel,n2
        T=FS['helper-skirt'];n3=normals(v,T);g=v+n3*.2
        yield g,T,3 if not st.get('dress') else 2,3,(Y-st.get('skirtlen',-3.2))[T],np.ones(T.shape),n3
    else: yield g,T,2,3,cut,sel,n2
def render(figs,W,H,cam,ss=3):
    w,h=W*ss,H*ss
    Z=np.full((h,w),1e9);I=np.zeros((h,w),np.int64);NB=np.zeros((h,w,3));base=0
    M=B.rot('x',cam.get('pitch',0))@B.rot('y',cam.get('yaw',0))
    for v,st in figs:
        for u,T,c0,c1,CUT,SEL,n in layers(v,st,st.get('sex','female')):
            u=(u+np.array(st.get('at',(0,0,0))))@M.T;n=n@M.T
            D=cam.get('dist',45);s=cam['scale']*ss*D/(D-u[:,2])
            P=np.stack([w/2+(u[:,0]-cam['cx'])*s,h/2-(u[:,1]-cam['cy'])*s,-u[:,2]],1)
            raster(P,n,T.astype(np.int64),c0+base,c1+base,CUT.astype(float),SEL.astype(float),w,h,Z,I,NB)
        base+=10
    h5=I%10==5;q=nd.binary_closing(h5,iterations=3*ss)&(I==0)
    if q.any():
        ix=nd.distance_transform_edt(~h5,return_distances=False,return_indices=True)
        I[q]=I[ix[0][q],ix[1][q]];NB[q]=NB[ix[0][q],ix[1][q]];Z[q]=Z[ix[0][q],ix[1][q]]
    return Z,I,NB
def hexc(s): return np.array([int(s[i:i+2],16) for i in(1,3,5)],float)
def shade(Z,I,NB,figs,ss=3,light=(-.55,.6,.6),soft=True):
    h,w=I.shape;out=np.zeros((h,w,4),np.float32)
    L=np.array(light);L=L/np.linalg.norm(L)
    n=NB/np.maximum(np.linalg.norm(NB,axis=2,keepdims=True),1e-9);n[n[...,2]<0]*=-1
    d=np.clip(n@L*.5+.5,0,1); d=nd.gaussian_filter(d,1.5)
    for k,(v,st) in enumerate(figs):
        for c,key in ((1,'skin'),(2,'top'),(3,'bottom'),(4,'shoe'),(5,'hair')):
            m=I==c+10*k
            if not m.any(): continue
            col=hexc(st[key]);t=d[m][:,None]
            q=np.where(t>.62,1.0,np.where(t>.42,.88,.74)) if not soft else .62+.46*t
            out[m,:3]=np.clip(col*q,0,255);out[m,3]=255
    im=Image.fromarray(out.astype(np.uint8),'RGBA')
    # premultiplied downsample
    return im.convert('RGBa').resize((w//ss,h//ss),Image.LANCZOS).convert('RGBA')
def smooth(p,closed=True,n=1.2):
    m='wrap' if closed else 'nearest'
    return np.stack([nd.gaussian_filter1d(p[:,k],n,mode=m) for k in(0,1)],1)
def topath(p,closed=True,step=1.1):
    from skimage.measure import approximate_polygon
    q=approximate_polygon(p,step)
    if len(q)<4: return ''
    if closed:
        q=q[:-1];n=len(q);d=f'M{q[0][0]:.1f} {q[0][1]:.1f}'
        for i in range(n):
            a,b,c,e=q[i-1],q[i],q[(i+1)%n],q[(i+2)%n]
            c1=b+(c-a)/6;c2=c-(e-b)/6
            d+=f'C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {c[0]:.1f} {c[1]:.1f}'
        return d+'Z'
    d=f'M{q[0][0]:.1f} {q[0][1]:.1f}';n=len(q)
    for i in range(n-1):
        a,b,c,e=q[max(i-1,0)],q[i],q[i+1],q[min(i+2,n-1)]
        c1=b+(c-a)/6;c2=c-(e-b)/6
        d+=f'C{c1[0]:.1f} {c1[1]:.1f} {c2[0]:.1f} {c2[1]:.1f} {c[0]:.1f} {c[1]:.1f}'
    return d
def outline(Z,I,ss=3,off=0,thr=.8):
    from skimage.measure import find_contours
    m=nd.gaussian_filter((I>0).astype(float),ss*1.6)
    if off: m=nd.gaussian_filter(nd.binary_dilation(I>0,iterations=int(off*ss)).astype(float),ss*2)
    outer=''
    for c in find_contours(np.pad(m,1),.5):
        if len(c)<70*ss: continue
        p=c[:,::-1]/ss; outer+=topath(smooth(p,True,ss*2.5))
    # inner depth edges
    z=np.where(I>0,Z,np.nan);A=nd.binary_erosion(I>0,iterations=int(5*ss))
    zf=np.where(I>0,Z,0)
    e=np.zeros_like(A)
    for ax in(0,1):
        d=abs(np.roll(zf,-ss//2-1,ax)-np.roll(zf,ss//2+1,ax));e|=d>thr
    e&=A
    from skimage.morphology import skeletonize,remove_small_objects
    e=nd.binary_closing(e,iterations=ss)
    sk=skeletonize(e);lab,n=nd.label(sk,np.ones((3,3)))
    inner=''
    for k in range(1,n+1):
        ys,xs=np.where(lab==k)
        if len(ys)<20*ss: continue
        S=set(zip(ys,xs))
        while len(S)>12*ss:
            def nb(p): return [(p[0]+i,p[1]+j) for i in(-1,0,1) for j in(-1,0,1) if (i or j) and (p[0]+i,p[1]+j) in S]
            # longest path by double BFS
            def bfs(s):
                pr={s:None};q=[s]
                for u in q:
                    for t in nb(u):
                        if t not in pr: pr[t]=u;q.append(t)
                return q[-1],pr
            a,_=bfs(next(iter(S)));b,pr=bfs(a);path=[]
            while b: path.append(b);b=pr[b]
            if len(path)<20*ss: S-=set(pr);continue
            p=np.array(path)[:,::-1]/ss; inner+=topath(smooth(p.astype(float),False,ss*2),False)
            for u in path:
                for i in range(-2,3):
                    for j in range(-2,3): S.discard((u[0]+i,u[1]+j))
    return outer,inner
