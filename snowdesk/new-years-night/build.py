import OpenEXR, numpy as np, base64, io, sys, os
from PIL import Image
sys.argv=['','',''];exec(open('grade.py').read().split("a, mist = load")[0])
q=lambda im,f,**k:(lambda b:(im.save(b,f,**k),'data:image/%s;base64,'%f.lower()+base64.b64encode(b.getvalue()).decode())[1])(io.BytesIO())
m,_=load('m_mask.exr');m=np.where(m>.75,255,np.where(m>.25,128,0)).astype('u1');tw=(m[...,2]==128);fg=m[...,1]>128;m[...,1][tw]=255;m[...,2][tw]=0;m[...,2][fg]=255;M=q(Image.fromarray(m),'PNG',optimize=True)
if os.path.exists('m_flash.exr'):
    f,_=load('m_flash.exr');f=np.clip(f/np.percentile(f[f.max(-1)>1e-4],99.3),0,1)**(1/2.2)*.8;F=q(Image.fromarray((f*255).astype('u1')),'JPEG',quality=88,subsampling=0)
else:F=q(Image.fromarray(np.zeros((9,16,3),'u1')),'JPEG')
B='data:image/jpeg;base64,'+base64.b64encode(open(sys.argv[1] or 'm_beauty.jpg','rb').read()).decode()
LB='data:image/jpeg;base64,'+base64.b64encode(open('m_label.jpg','rb').read()).decode()
s=open('page.html').read().replace('@@LABEL@@',LB).replace('@@LABOX@@',open('m_label.json').read()).replace('@@BG@@',B).replace('@@FLASH@@',F).replace('@@MASK@@',M);open('index.html','w').write(s);print(len(s)>>10,'KB')
