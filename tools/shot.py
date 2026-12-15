#!/usr/bin/env python3
"""shot.py out.png [frames] [button ...]: run that many frames holding the buttons, save the picture.
Set variables first with NAME=value arguments, e.g. nInv=3 inv=1,2,3"""
import sys
from emu import Emu

e = Emu()
n = int(sys.argv[2]) if len(sys.argv) > 2 else 5
btn = [a for a in sys.argv[3:] if "=" not in a]
e.run(2)
for a in sys.argv[3:]:
    if "=" in a:
        k, v = a.split("=")
        for i, x in enumerate(v.split(",")):
            e.ram[e.sym[k] - 0x80 + i] = int(x)
e.run(n, *btn)
print("lines per frame:", [f[0] for f in e.frames[-3:]], "picture lines:", len(e.frames[-1][1]))
e.image(sys.argv[1])
