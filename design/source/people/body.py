import numpy as np, json, gzip, math
from PIL import Image, ImageDraw
D='/tmp/w/anny_x/anny/data/mpfb2/'
V=[];F=[];g=None
for l in open(D+'3dobjs/base.obj'):
    if l.startswith('v '): V.append([float(x) for x in l.split()[1:4]])
    elif l.startswith('g '): g=l.split()[1]
    elif l.startswith('f '):
        if g.startswith('joint') : continue
        F.append((g,[int(x.split('/')[0])-1 for x in l.split()[1:]]))
V0=np.array(V)
def tgt(n,s):
    d=np.zeros_like(V0)
    for l in gzip.open(D+'targets/'+n+'.target.gz','rt'):
        p=l.split()
        if len(p)==4 and p[0][0]!='#': d[int(p[0])]=[float(x) for x in p[1:]]
    return d*s
def shape(sex):
    v=V0.copy()
    for n,s in [(f'macrodetails/caucasian-{sex}-young',.4),(f'macrodetails/african-{sex}-young',.3),(f'macrodetails/asian-{sex}-young',.3),
      (f'macrodetails/universal-{sex}-young-averagemuscle-averageweight',.5),(f'macrodetails/universal-{sex}-young-averagemuscle-minweight',.5),
      (f'macrodetails/proportions/{sex}-young-averagemuscle-averageweight-idealproportions',.8),
      (f'macrodetails/height/{sex}-young-averagemuscle-averageweight-maxheight',.25)]: v+=tgt(n,s)
    return v
SH={s:shape(s) for s in('female','male')}
R=json.load(open(D+'rigs/standard/rig.game_engine.json'));W=json.load(open(D+'rigs/standard/weights.game_engine.json'))['weights']
VG=json.load(open(D+'mesh_metadata/basemesh_vertex_groups.json'))
names=[];
def add(b):
    if b in names: return
    p=R[b]['parent']
    if p: add(p)
    names.append(b)
for b in R: add(b)
ix={b:i for i,b in enumerate(names)}
WM=np.zeros((len(V0),len(names)))
for b,l in W.items():
    for i,w in l: WM[i,ix[b]]=w
# helpers without weights: copy nearest body vertex
nz=WM.sum(1)
body=np.arange(13380)
bad=np.where(nz<1e-6)[0]
for i in bad:
    WM[i]=WM[body[np.argmin(((V0[body]-V0[i])**2).sum(1))]]
WM/=np.maximum(WM.sum(1,keepdims=True),1e-9)
def cube(v,n):
    a,b=VG[n][0]; return v[a:b+1].mean(0)
def joint(v,b,e):
    j=R[b][e]
    s=j['strategy']
    if s=='CUBE': return cube(v,j['cube_name'])
    if 'vertex_indices' in j: return v[j['vertex_indices']].mean(0)
    if 'vertex_index' in j: return v[j['vertex_index']]
    raise Exception(str(j))
def rot(ax,deg):
    a=math.radians(deg);c,s=math.cos(a),math.sin(a);x,y,z={'x':(1,0,0),'y':(0,1,0),'z':(0,0,1)}[ax]
    K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]]);return np.eye(3)+s*K+(1-c)*K@K
def eul(s):
    M=np.eye(3)
    for ax,d in s: M=rot(ax,d)@M
    return M
def axrot(u,deg):
    u=u/np.linalg.norm(u);a=math.radians(deg);x,y,z=u
    K=np.array([[0,-z,y],[z,0,-x],[-y,x,0]]);return np.eye(3)+math.sin(a)*K+(1-math.cos(a))*K@K
def between(a,b):
    a=a/np.linalg.norm(a);b=b/np.linalg.norm(b);c=np.cross(a,b);d=a@b
    if d>1-1e-9: return np.eye(3)
    K=np.array([[0,-c[2],c[1]],[c[2],0,-c[0]],[-c[1],c[0],0]]);return np.eye(3)+K+K@K/(1+d)
def pose(sex,P):
    """P[bone]= {'r':[(axis,deg)..]} rotation relative to parent (world axes) or {'d':(x,y,z),'t':twist} aim. x=subject's left, y up, z front"""
    v=SH[sex]
    H={b:joint(v,b,'head') for b in names};T={b:joint(v,b,'tail') for b in names}
    G={};O={}
    for b in names:
        p=R[b]['parent']; PG=G[p] if p else np.eye(3)
        O[b]=(O[p]+PG@(H[b]-H[p])) if p else H[b]
        q=P.get(b,{})
        M=PG
        if 'r' in q: M=PG@eul(q['r'])
        if 'c' in q:
            sd=b[-1];u=PG@(H['index_01_'+sd]-H['pinky_01_'+sd]);M=axrot(u,q['c'])@PG
        if 'd' in q:
            d=np.array(q['d'],float); M=between(PG@(T[b]-H[b]),d)@PG
            if 't' in q: M=axrot(d,q['t'])@M
        G[b]=M
    out=np.zeros_like(v)
    for b in names:
        w=WM[:,ix[b]]; m=w>1e-6
        out[m]+=w[m,None]*((v[m]-H[b])@G[b].T+O[b])
    return out,O
def curl(P,side,deg,thumb=10):
    sg=1 if side=='l' else -1
    for f in('index','middle','ring','pinky'):
        for k in('01','02','03'): P[f'{f}_{k}_{side}']={'c':deg}
    return P
