import sys, cv2, numpy as np
import os; sys.path.insert(0, os.path.dirname(os.path.abspath(__file__))); import detect
img=cv2.imread(sys.argv[1]); h,w=img.shape[:2]
base=detect.analyse(sys.argv[1])['raster']; print(base)
rng=np.random.default_rng(1); ok=0; N=40
for i in range(N):
    src=np.float32([[0,0],[w,0],[w,h],[0,h]]); dst=np.float32(src+rng.uniform(-0.12,0.12,(4,2)).astype(np.float32)*np.float32([w,h]))
    M=cv2.getPerspectiveTransform(src,dst); im=cv2.warpPerspective(img,M,(w,h))
    im=cv2.convertScaleAbs(im,alpha=rng.uniform(0.55,1.3),beta=rng.uniform(-30,30))
    cv2.imwrite(os.path.join(os.environ.get('TMPDIR','/tmp'),'xflow_t.jpg'),im)
    try: r=detect.analyse(os.path.join(os.environ.get('TMPDIR','/tmp'),'xflow_t.jpg'))['raster']
    except Exception as e: print(i,'FEHLER',e); continue
    strip=[[c.rstrip('?') for c in row] for row in r]; good=strip==[[c.rstrip('?') for c in row] for row in base]
    ok+=good; print(i,'ok' if good else r)
print(f'{ok}/{N}')
