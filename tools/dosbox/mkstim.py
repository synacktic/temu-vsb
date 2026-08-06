"""Hand-assemble a DOS .COM that drives the Tandy chip through steady test
signals. No game, no input, no timing library - it waits on the BIOS tick at
0040:006C, which is memory rather than a port and so is not one of the things
TEMU traps."""
import struct
def asm(phases):
    c = bytearray()
    c += b'\x31\xC0'            # xor ax,ax
    c += b'\x8E\xC0'            # mov es,ax
    c += b'\xBA\xC0\x00'        # mov dx,00C0h
    for writes, ticks in phases:
        for b in writes:
            c += b'\xB0' + bytes([b])   # mov al,imm8
            c += b'\xEE'                # out dx,al
        # bx = now
        c += b'\x26\xA1\x6C\x04'        # mov ax,es:[046C]
        c += b'\x89\xC3'                # mov bx,ax
        loop = len(c)
        c += b'\x26\xA1\x6C\x04'        # mov ax,es:[046C]
        c += b'\x29\xD8'                # sub ax,bx
        c += b'\x3D' + struct.pack('<H', ticks)   # cmp ax,ticks
        rel = loop - (len(c) + 2)
        c += b'\x72' + struct.pack('<b', rel)     # jb loop
    c += b'\xCD\x20'            # int 20h
    return bytes(c)

def tone(ch, period, att):
    lat = 0x80 | (ch << 5) | (period & 0x0F)
    return [lat, (period >> 4) & 0x3F, 0x90 | (ch << 5) | (att & 15)]
def quiet_all():
    return [0x9F, 0xBF, 0xDF, 0xFF]
def noise(mode, att):
    return [0xE0 | mode, 0xF0 | (att & 15)]

T = 18   # ~1 second at 18.2 Hz
phases = [
    (quiet_all(), 9),                       # 0.5s silence, a clean baseline
    (tone(0, 500, 0), T),                         # 1s  tone ch0, period 500 (~224 Hz)
    ([0x9F] + tone(0, 100, 0), T),                # 1s  tone ch0, period 100 (~1119 Hz)
    ([0x9F] + noise(4, 0), T),                    # 1s  WHITE noise, period 32
    ([0xFF] + noise(6, 0), T),                    # 1s  WHITE noise, period 128
    ([0xFF] + noise(0, 0), T),                    # 1s  PERIODIC noise, period 32
    (quiet_all(), 9),                             # 0.5s silence
]
open('STIM.COM','wb').write(asm(phases))
print("STIM.COM:", len(asm(phases)), "bytes")
print("phases: silence, tone p500, tone p100, white p32, white p128, periodic p32, silence")
