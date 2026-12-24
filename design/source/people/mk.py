import sys;sys.path.insert(0,'/tmp/w/s')
import numpy as np,body as B,rend as R,json
from duo import S
from heads import ph,REST
from poses import m
from skimage.measure import find_contours
from scipy import ndimage as nd
CU=float(sys.argv[1]) if len(sys.argv)>1 else -38
def ph2(nod): 
    p=ph(nod=nod);p.update(m(upperarm_l=(.14,-.93,.3),lowerarm_l=(-.28,.5,.8),hand_l=(-.2,.8,.5)))
    B.curl(p,'l',CU,0);[p.pop(f'{f}_01_l') for f in ()];return p
V={'him_l':('him',m(**REST),90,190,0,9.0,1000,1000),'her_l':('her',m(**REST),-90,190,0,8.0,1000,1000),
   'him_p':('him',ph2(14),62,120,-.0,6.6,1200,1200),'her_p':('her',ph2(14),-62,120,0,5.9,1200,1200)}
def tr(M,g=5,mn=80,st=1.0,sm=7):
    d=''
    for q in find_contours(np.pad(nd.gaussian_filter(M.astype(float),g),2),.5):
        if len(q)<mn: continue
        d+=R.topath(R.smooth(q[:,::-1]/2-1,True,sm),True,st)
    return d
def big(M,n):
    l,k=nd.label(M);z=nd.sum(M,l,range(1,k+1));return np.isin(l,[i+1 for i,s in enumerate(z) if s>n])
O={}
for k,(w,p,y,sc,cx,cy,W,H) in V.items():
    st=dict(S[w],hairst='bald',**(dict(nw=9,nd=9,sl=0) if k[-1]=='l' else dict(nw=1.05,nd=.72,sl=4.1) if w=='him' else {}));v,_=B.pose(st['sex'],p)
    Z,I,N=R.render([(v,st)],W,H,dict(yaw=y,pitch=0,scale=sc,cx=cx,cy=cy,dist=60),ss=2)
    n=N/np.maximum(np.linalg.norm(N,axis=2,keepdims=True),1e-9);n[n[...,2]<0]*=-1
    L=np.array((.55 if w=='him' else -.55,.55,.6));L/=np.linalg.norm(L)   # both lit from the middle (sun / moon side)
    t=nd.gaussian_filter(np.where(I>0,n@L*.5+.5,.6),5)
    top=big(I==2,12000);al=(I>0)&~((I==2)&~top);al=big(al,9000);bot=I==3;top=nd.binary_closing(np.pad(top,20),iterations=8)[20:-20,20:-20]&al
    skin=al&~top&~bot
    O[k]=dict(w=W,h=H,all=tr(al),skin=tr(nd.binary_dilation(skin,iterations=3)&al,3),top=tr(top),bot=tr(bot),
      sk1=tr(skin&(t<.62),6,160),sk2=tr(skin&(t<.44),6,160),t1=tr(top&(t<.62),7,200),t2=tr(top&(t<.42),7,200))
json.dump(O,open('/tmp/w/s/n/duo.json','w'));print({k:{a:len(str(b)) for a,b in o.items()} for k,o in O.items()})
