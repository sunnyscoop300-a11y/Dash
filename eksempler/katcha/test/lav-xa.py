#!/usr/bin/env python3
# Laver xa.bin/xa.cue: sektor 20 er XA-lyd (stereo, 37,8 kHz, 4-bit,
# alle samples +0x700), sektor 21 er data med "KATCHA".
import os
her = os.path.dirname(os.path.abspath(__file__))
bcd = lambda v: (v // 10) * 16 + v % 10
def sektor(lba, sub, data):
    a = lba + 150
    s = b"\x00" + b"\xff" * 10 + b"\x00"
    s += bytes([bcd(a // 4500), bcd(a // 75 % 60), bcd(a % 75), 2])
    s += bytes(sub) * 2
    s += data
    return s + b"\x00" * (2352 - len(s))
gruppe = bytes([0x04] * 16) + bytes([0x77] * 112)       # skift 4, filter 0, nibble 7
lyd = gruppe * 18 + b"\x00" * 20
data = b"KATCHA" + b"\x00" * 2042
with open(os.path.join(her, "xa.bin"), "wb") as f:
    for lba in range(40):
        if lba == 20:
            f.write(sektor(lba, [1, 0, 0x64, 0x01], lyd))     # fil 1, kanal 0, lyd+form2+realtid, stereo
        elif lba == 21:
            f.write(sektor(lba, [1, 0, 0x08, 0x00], data))    # data
        else:
            f.write(sektor(lba, [0, 0, 0x08, 0x00], b"\x00" * 2048))
open(os.path.join(her, "xa.cue"), "w").write('FILE "xa.bin" BINARY\n  TRACK 01 MODE2/2352\n    INDEX 01 00:00:00\n')
