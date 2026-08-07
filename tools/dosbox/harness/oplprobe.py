"""Program the OPL3 rhythm section directly and hold each configuration for a
second, so its spectrum can be measured rather than guessed at."""
import struct, sys, json
def build(cases, out):
    c=bytearray()
    def wr(reg,val,bank=0):
        idx,dat=(0x388,0x389) if bank==0 else (0x38A,0x38B)
        c.extend(b'\xBA'+struct.pack('<H',idx)); c.extend(b'\xB0'+bytes([reg&0xFF])); c.append(0xEE)
        c.extend(b'\xB9'+struct.pack('<H',30)); c.extend(b'\xEC\xE2\xFD')
        c.extend(b'\xBA'+struct.pack('<H',dat)); c.extend(b'\xB0'+bytes([val&0xFF])); c.append(0xEE)
        c.extend(b'\xBA'+struct.pack('<H',idx)); c.extend(b'\xB9'+struct.pack('<H',60)); c.extend(b'\xEC\xE2\xFD')
    def wait(t):
        c.extend(b'\x26\xA1\x6C\x04\x89\xC3'); st=len(c)
        c.extend(b'\x26\xA1\x6C\x04\x29\xD8'); c.extend(b'\x3D'+struct.pack('<H',t))
        c.extend(b'\x72'+struct.pack('<b',st-(len(c)+2)))
    c.extend(b'\x31\xC0\x8E\xC0')
    wr(0x05,0x01,1); wr(0x01,0x20)
    for op in (0x11,0x12,0x14,0x15,0x10,0x13):
        wr(0x20+op,0x21); wr(0x40+op,0x3F); wr(0x60+op,0xF0); wr(0x80+op,0x0F)
    for ch in (6,7,8): wr(0xC0+ch,0x30)
    wr(0xBD,0x20); wait(9)
    for cs in cases:
        for reg,val in cs['regs']: wr(reg,val)
        wr(0xBD,0x20); wr(0xBD,0x20|cs['bd']); wait(18)
    wr(0xBD,0x20); wait(9); c.extend(b'\xCD\x20')
    open(out,'wb').write(bytes(c))
    return len(c)
