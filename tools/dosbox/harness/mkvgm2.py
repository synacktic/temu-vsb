"""VGM -> DOS .COM replayer, with a nested delay loop so one outer iteration
is roughly one VGM tick (1/44100 s). INNER is the calibration knob."""
import gzip, struct, sys
def parse(path, seconds):
    d=gzip.open(path,'rb').read()
    rel=struct.unpack('<I',d[0x34:0x38])[0]; off=0x34+rel
    ev=[];i=off;t=0
    while i<len(d):
        c=d[i]
        if   c==0x50: ev.append((t,d[i+1])); i+=2
        elif c==0x61: t+=struct.unpack('<H',d[i+1:i+3])[0]; i+=3
        elif c==0x62: t+=735;i+=1
        elif c==0x63: t+=882;i+=1
        elif c==0x66: break
        elif 0x70<=c<=0x7F: t+=(c&15)+1;i+=1
        elif c in (0x4F,0x30): i+=2
        else: i+=1
    return [e for e in ev if e[0] <= seconds*44100]

def build(vgm,out,seconds,INNER):
    ev=parse(vgm,seconds)
    items=[];last=0
    for t,b in ev:
        items.append((min(0xFFFE,t-last), b)); last=t
    c=bytearray()
    c += b'\xFC'                                  # cld
    c += b'\xBE\x00\x00'; sip=2                   # mov si,DATA
    c += b'\xBA\xC0\x00'                          # mov dx,00C0h
    top=len(c)
    c += b'\xAD'                                  # lodsw  (delay)
    c += b'\x3D\xFF\xFF'                          # cmp ax,FFFF
    c += b'\x74'; je=len(c); c += b'\x00'         # je done
    c += b'\x89\xC1'                              # mov cx,ax   outer
    c += b'\xE3\x09'                              # jcxz +9  -> skip delay
    outer=len(c)
    c += b'\x51'                                  # push cx
    c += b'\xB9' + struct.pack('<H',INNER)        # mov cx,INNER
    c += b'\xE2\xFE'                              # loop $
    c += b'\x59'                                  # pop cx
    c += b'\xE2' + struct.pack('<b', outer-(len(c)+2))  # loop outer
    c += b'\xAC'                                  # lodsb  (value)
    c += b'\xEE'                                  # out dx,al
    c += b'\xEB' + struct.pack('<b', top-(len(c)+2))
    c[je] = len(c)-(je+1)
    c += b'\xCD\x20'
    struct.pack_into('<H', c, sip, 0x100+len(c))
    data=bytearray()
    for d_,b in items: data += struct.pack('<H',d_) + bytes([b])
    data += b'\xFF\xFF\x00'
    open(out,'wb').write(bytes(c)+bytes(data))
    print(f"{out}: {len(c)+len(data)}B, {len(items)} writes, INNER={INNER}")
build(sys.argv[1],sys.argv[2],float(sys.argv[3]),int(sys.argv[4]))
