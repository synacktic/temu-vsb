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
BadOption       db      '■─[ TEMU ]─────────────────────────[ Error ]─■',0Dh,0Ah
                db      '│  Invalid option - see below legal options  │',0Dh,0Ah
                db      '■────────────────────────────────────────────■',0Dh,0Ah
HelpText        db      '■─[ TEMU ]──────────────────────────[ Help ]─■',0Dh,0Ah
                db      '│ Tandy 3-voice & DSS emulator for Covox&386 │',0Dh,0Ah
                db      '│ Syntax : TEMU {/SLT};   Available options: │',0Dh,0Ah
IFDEF FMOUT
IFDEF HYBRID
                db      '│ Tones go to the OPL FM chip at 388h,       │',0Dh,0Ah
                db      '│ noise to the Sound Blaster DAC. Both       │',0Dh,0Ah
                db      '│ chips are required. No /N or /A.           │',0Dh,0Ah
ELSE
                db      '│ Output is the OPL FM chip at 388h.         │',0Dh,0Ah
                db      '│ Tones exact. Noise is a SIMULATION:        │',0Dh,0Ah
                db      '│ the snare from OPL rhythm mode.            │',0Dh,0Ah
                db      '│ /N   - Enable the noise channel            │',0Dh,0Ah
                db      '│ /A   - OPL2 (AdLib) output, no OPL3        │',0Dh,0Ah
                db      '│ /R   - noise follows the rate (A/B)        │',0Dh,0Ah
                db      '│ /F   - freeze the noise phase (A/B)        │',0Dh,0Ah
ENDIF
ELSE
                db      '│ /S   - Use PC speaker for output           │',0Dh,0Ah
                db      '│ /B   - Use Sound Blaster DAC at 220h       │',0Dh,0Ah
                db      '│ /L#  - Use Covox in LPT# (1-4) for output  │',0Dh,0Ah
ENDIF
                db      '│ /T## - Set IRQ0 frequence in kHz (12-44)   │',0Dh,0Ah
                db      '│ /U   - Unload a resident TEMU              │',0Dh,0Ah
IFDEF FMOUT
                db      '│ No output switch: this build is OPL3 only. │',0Dh,0Ah
ELSE
                db      '│ Default output device is SeleN sound card. │',0Dh,0Ah
ENDIF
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
