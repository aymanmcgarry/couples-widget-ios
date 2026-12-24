import csv,sys,random,collections,os,urllib.request,concurrent.futures as cf
from PIL import Image,ImageOps,ImageDraw
import io
L={'romance':'/m/01pxgq','kiss':'/m/0db6d','hug':'/m/025s9qt','selfie':'/m/0sgh53y','sunset':'/m/01b2w5','latte':'/m/01nr56','puppy':'/m/0d7s3w','smile':'/m/019nj4','city':'/m/01n32','breakfast':'/m/0hz4q','hiking':'/m/012v4j','beach':'/m/0b3yr'}
N={'romance':60,'kiss':40,'hug':20,'selfie':40,'smile':60}
by=collections.defaultdict(list)
for f,s in(('vl.csv','validation'),('tl.csv','test')):
  for r in csv.reader(open(f)):
    if r[-1]=='1':
      for k,v in L.items():
        if v==r[2]:by[k].append((s,r[0]))
random.seed(4)
os.makedirs('im',exist_ok=True)
def g(t):
  s,i=t;p=f'im/{i}.jpg'
  if not os.path.exists(p):
    try:d=urllib.request.urlopen(f'https://open-images-dataset.s3.amazonaws.com/{s}/{i}.jpg',timeout=40).read();im=Image.open(io.BytesIO(d)).convert('RGB');im.save(p,quality=92)
    except Exception as e:return None
  return i
for k in L:
  x=by[k];print(k,len(x));x=random.sample(x,min(len(x),N.get(k,20)))
  with cf.ThreadPoolExecutor(12) as e:ids=[i for i in e.map(g,x) if i]
  by[k]=ids
def sheet(name,ids,c=12):
  o=Image.new('RGB',(c*160,((len(ids)+c-1)//c)*175),'white');d=ImageDraw.Draw(o)
  for n,i in enumerate(ids):
    im=Image.open(f'im/{i}.jpg');im.thumbnail((158,158));o.paste(im,(n%c*160,n//c*175));d.text((n%c*160,n//c*175+159),i,fill='black')
  o.save(f'/tmp/w/s_{name}.jpg')
sheet('ppl',by['romance']+by['kiss']+by['hug'])
sheet('self',by['selfie']+by['smile'])
sheet('sc',sum([by[k] for k in ('sunset','latte','puppy','city','breakfast','hiking','beach')],[]),14)
