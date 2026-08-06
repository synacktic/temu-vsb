# Building TEMU without the 386

Everything needed is already in `~/uhome/DOS`, in the Borland Pascal 7.01 tree.
No installer required - copy the binaries.

    BP.old/BIN/  ->  TASM.EXE TLINK.EXE TPC.EXE
                     DPMILOAD.EXE DPMIMEM.DLL DPMI16BI.OVL RTM.EXE

Layout the build expects:

    C:\BIN\              the tools above
    C:\SRC\              386p*.asm, 386r*.asm
    C:\SRC\TEMU\         temu.asm, t386*.asm, samples.asm

Then `dosbox -conf build.conf --exit` runs:

    tasm  /m2 temu.asm
    tlink /3 /t /x temu.obj, temu.com

**TLINK 5.1 here is the DPMI-hosted one** - the same build that fails on the 386
with "unable to open dpmimem.dll", and which DELETES its output file on the way
down. It works fine under DOSBox provided DPMILOAD.EXE, DPMIMEM.DLL,
DPMI16BI.OVL and RTM.EXE sit beside it, because DOSBox supplies the DPMI host
the bare 386 did not.

VERIFIED: this produces `TEMUN2.COM` **byte-identical** to the binary built on
the 386 - same 21,369 bytes, `cmp` clean. So the local toolchain is not merely
equivalent, it is the same toolchain producing the same output.

Combined with the test harness in this directory, the whole edit / build /
measure cycle runs locally in seconds. For reference, the same cycle on the 386
was: Kermit upload, assemble, link, reboot to clear a resident TEMU, listen.

TPC.EXE is here too, so ANGRY16 can be built the same way.
