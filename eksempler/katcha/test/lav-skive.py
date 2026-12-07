#!/usr/bin/env python3
# Laver Katchas test-skive: test.iso (2048) og test.bin/test.cue (MODE2/2352)
# med SYSTEM.CNF → \KATCHA\TEST.EXE. Kræver genisoimage.
import os, struct, subprocess, sys, tempfile
her = os.path.dirname(os.path.abspath(__file__))
kode = open(os.path.join(her, "exe.text"), "rb").read()
kode += b"\0" * (-len(kode) % 2048)
hoved = bytearray(2048)
hoved[0:8] = b"PS-X EXE"
struct.pack_into("<IIII", hoved, 0x10, 0x80010000, 0x12345678, 0x80010000, len(kode))
struct.pack_into("<II", hoved, 0x30, 0x801ffff0, 0)
with tempfile.TemporaryDirectory() as d:
    os.makedirs(os.path.join(d, "KATCHA"))
    open(os.path.join(d, "KATCHA", "TEST.EXE"), "wb").write(bytes(hoved) + kode)
    open(os.path.join(d, "SYSTEM.CNF"), "w").write("BOOT = cdrom:\\KATCHA\\TEST.EXE;1\r\nTCB = 4\r\nEVENT = 10\r\nSTACK = 801FFFF0\r\n")
    subprocess.run(["genisoimage", "-quiet", "-V", "KATCHA", "-o", os.path.join(her, "test.iso"), d], check=True)
iso = open(os.path.join(her, "test.iso"), "rb").read()
bcd = lambda v: (v // 10) * 16 + v % 10
with open(os.path.join(her, "test.bin"), "wb") as f:
    for lba in range(len(iso) // 2048):
        a = lba + 150
        sek = b"\x00" + b"\xff" * 10 + b"\x00"
        sek += bytes([bcd(a // 4500), bcd(a // 75 % 60), bcd(a % 75), 2])
        sek += b"\x00\x00\x08\x00" * 2           # subheader: data, form 1
        sek += iso[lba * 2048:(lba + 1) * 2048]
        sek += b"\x00" * 280                      # EDC/ECC (bruges ikke)
        f.write(sek)
open(os.path.join(her, "test.cue"), "w").write('FILE "test.bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n')
print("test.iso, test.bin, test.cue:", len(iso) // 2048, "sektorer")
