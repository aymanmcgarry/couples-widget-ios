import sys;sys.path.insert(0,'/tmp/w/s')
import numpy as np,body as B,rend as R
from poses import m
from PIL import Image
# he/she stand in profile, phone held in front of the chest, looking at it
def pz(hx,nod,ph=1):
    return m(spine_02=[('x',4)],spine_03=[('x',5)],neck_01=[('x',6)],head=[('x',nod)],
     upperarm_l=(.16,-.93,.33),lowerarm_l=(-.18,.38,.9),hand_l=(-.25,.6,.75),
     upperarm_r=(-.16,-.95,.25),lowerarm_r=(.2,.25,.94),hand_r=(.3,.45,.8),thigh_l=(0,-1,0),calf_l=(0,-1,0),thigh_r=(0,-1,0),calf_r=(0,-1,0))
P=pz(0,8)
S={'him':dict(sex='male',hairst='short',hairvol=.2,skin='#c98a62',top='#ffffff',bottom='#1B0B5E',shoe='#000000',hair='#2a1a14'),
 'her':dict(sex='female',hairst='long',hairvol=.22,skin='#e0a07a',top='#FF5C7A',bottom='#1B0B5E',shoe='#000000',hair='#3a1420')}
if __name__=='__main__':
    o=Image.new('RGBA',(1800,1000),'#8fb8ff');x=0
    for k,y in(('him',90),('her',-90),('him',50),('her',-50)):
        st=S[k];v,O=B.pose(st['sex'],P)
        Z,I,N=R.render([(v,st)],450,900,dict(yaw=y,pitch=0,scale=105,cx=0,cy=5.8,dist=60),ss=2)
        im=R.shade(Z,I,N,[(v,st)],ss=2,soft=False);o.paste(im,(x,50),im);x+=450
    o.convert('RGB').save('/tmp/w/duo.jpg')
