import sys;sys.path.insert(0,'/tmp/w/s')
import numpy as np,body as B,rend as R,pickle
from poses import m
from duo import S
from PIL import Image,ImageDraw
from skimage.measure import find_contours
from scipy import ndimage as nd
REST=dict(upperarm_l=(.16,-.98,.0),lowerarm_l=(.05,-.97,.2),upperarm_r=(-.16,-.98,.0),lowerarm_r=(-.05,-.97,.2),thigh_l=(0,-1,0),calf_l=(0,-1,0),thigh_r=(0,-1,0),calf_r=(0,-1,0))
def ph(dx=0,nod=4,up=0):
    return m(spine_02=[('x',2)],spine_03=[('x',3)],neck_01=[('x',4)],head=[('x',nod)],
     upperarm_l=(.12,-.86+up*.3,.5+up*.3),lowerarm_l=(-.2,.55,.8),hand_l=(-.12,.72,.68),
     upperarm_r=(-.16,-.98,.12),lowerarm_r=(.05,-.9,.4),thigh_l=(0,-1,0),calf_l=(0,-1,0),thigh_r=(0,-1,0),calf_r=(0,-1,0))
V={'him_level':('him',m(**REST),90,1000,1000,250,7.6),'her_level':('her',m(**REST),-90,1000,1000,250,7.6),
   'him_ph':('him',ph(nod=12),68,1000,1200,120,6.2),'her_ph':('her',ph(nod=12),-68,1000,1200,120,6.2)}
if __name__=='__main__':
  W=Image.new('RGB',(2000,2200),'#9fc0ff')
  for i,(k,(w,p,y,w_,h_,sc,cy)) in enumerate(V.items()):
    st=dict(S[w],hairst='bald');v,O=B.pose(st['sex'],p)
    if k=='x':pass
    Z,I,N=R.render([(v,st)],w_,h_,dict(yaw=y,pitch=0,scale=sc,cx=0.0,cy=cy,dist=60),ss=2)
    im=R.shade(Z,I,N,[(v,st)],ss=2,soft=False)
    im.save(f'/tmp/w/s/out/{k}.png');pickle.dump((I,N),open(f'/tmp/w/s/out/{k}.pkl','wb'))
    x,y0=i%2*1000,i//2*1000;W.paste(im,(x,y0),im);d=ImageDraw.Draw(W)
    for g in range(0,1000,100):
      d.line([(x+g,y0),(x+g,y0+h_)],fill='#6f90d0');d.text((x+g+2,y0+2),str(g),fill='black')
    for g in range(0,h_,100): d.line([(x,y0+g),(x+1000,y0+g)],fill='#6f90d0');d.text((x+2,y0+g+2),str(g),fill='black')
  W.save('/tmp/w/heads.jpg')
