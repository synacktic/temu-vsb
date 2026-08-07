;░▒▓█▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀▀█▓▒░
;░▒▓█         Disney Sound Source emulator for Covox & PC-Squeaker        █▓▒░
;░▒▓█                (C)opyright 1993 by FRIENDS software                 █▓▒░
;░▒▓█                           Data segment                              █▓▒░
;░▒▓█▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄▄█▓▒░

Header          db      '■─[ TEMU ]─────────────────────[ Installed ]─■',0Dh,0Ah
                db      '│ Tandy 3-voice & DSS emulator for Covox&386 │',0Dh,0Ah
                db      '│ (C)opyright >',??date,'< by FRIENDS software │',0Dh,0Ah
                db      '│ Version 3.03              TEMU /? for help │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'
ReconfOK        db      'TEMU reconfigured.',0Dh,0Ah,'$'
NoResident      db      'No resident TEMU to reconfigure.',0Dh,0Ah,'$'
BadOption       db      '■─[ TEMU ]─────────────────────────[ Error ]─■',0Dh,0Ah
                db      '│  Invalid option - see below legal options  │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah
HelpText        db      '■─[ TEMU ]──────────────────────────[ Help ]─■',0Dh,0Ah
                db      '│ Tandy 3-voice & DSS emulator for Covox&386 │',0Dh,0Ah
                db      '│ Syntax : TEMU {/SLT};   Available options: │',0Dh,0Ah
                db      '│ Output   /B[xxx] SoundBlaster DAC (220h)   │',0Dh,0Ah
                db      '│          /S      PC speaker                │',0Dh,0Ah
                db      '│          /L#     Covox on LPT# (1-4)       │',0Dh,0Ah
                db      '│          /O      OPL FM chip at 388h       │',0Dh,0Ah
                db      '│          /Y      hybrid: OPL tones,        │',0Dh,0Ah
                db      '│                  noise on the DAC          │',0Dh,0Ah
                db      '│ Noise    /W      original sample table     │',0Dh,0Ah
                db      '│          (default is the LFSR)             │',0Dh,0Ah
                db      '│ Chip     /C      SN76496 as in a PCjr      │',0Dh,0Ah
                db      '│          (default NCR8496, as Tandy)       │',0Dh,0Ah
                db      '│ OPL only /N enable  /A OPL2  /F freeze     │',0Dh,0Ah
                db      '│          /P parked  /R follow the rate     │',0Dh,0Ah
                db      '│ Timing   /T##    IRQ0 rate, kHz (12-44)    │',0Dh,0Ah
                db      '│ Resident /Z reconfigure   /U unload        │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'

Unloaded        db      '■─[ TEMU ]──────────────────────[ Unloaded ]─■',0Dh,0Ah
                db      '│ Supervisor removed, CPU back in real mode  │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'
FreeFailed      db      '■─[ TEMU ]─────────────────────────[ Error ]─■',0Dh,0Ah
                db      '│ Unloaded, but its memory would not free    │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'
NotLoaded       db      '■─[ TEMU ]─────────────────────────[ Error ]─■',0Dh,0Ah
                db      '│ Nothing to unload - TEMU is not resident   │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'
UnloadFailed    db      '■─[ TEMU ]─────────────────────────[ Error ]─■',0Dh,0Ah
                db      '│ Resident TEMU refused to unload            │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'

NoSB            db      '■─[ TEMU ]─────────────────────────[ Error ]─■',0Dh,0Ah
                db      '│ No Sound Blaster DSP answered at 220h      │',0Dh,0Ah
                db      '│ Run A16INIT first, or check SB_BASE        │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah,'$'
