import struct, subprocess, numpy as np, os
base=bytearray(open('VGMT.COM','rb').read())
i=base.find(b'\xB9'+struct.pack('<H',599))
TARGET=11.949
def run(inner):
    b=bytearray(base); struct.pack_into('<H',b,i+1,inner)
    open('VGMF.COM','wb').write(bytes(b))
    open('cal.conf','w').write(open('oplfm.conf').read().replace('vgmt.com','VGMF.COM'))
    if os.path.exists('cal.raw'): os.remove('cal.raw')
    env=dict(os.environ, SDL_VIDEODRIVER='dummy', SDL_AUDIODRIVER='disk',
             SDL_DISKAUDIOFILE='/tmp/dbx/cal.raw')
    subprocess.run(['dosbox','-conf','cal.conf','--exit'],env=env,
                   stdout=subprocess.DEVNULL,stderr=subprocess.DEVNULL,timeout=300)
    x=np.frombuffer(open('cal.raw','rb').read(),dtype='<f4')[0::2]
    nz=np.nonzero(np.abs(x)>200/32768)[0]
    return (nz[-1]-nz[0])/48000
lo,hi=599,971
for _ in range(5):
    mid=(lo+hi)//2
    d=run(mid)
    print(f"  INNER={mid:4d} -> {d:6.3f}s  (target {TARGET})")
    if abs(d-TARGET)<0.06: break
    if d<TARGET: lo=mid
    else: hi=mid
print(f"final INNER={mid}")
