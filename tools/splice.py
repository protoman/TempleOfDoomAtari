#!/usr/bin/env python3
"""splice.py rom bank=other.bin ...: each `bank` of rom becomes bank 6 of `other` (the display, assembled with another
set of maps)."""
import sys
rom = bytearray(open(sys.argv[1], "rb").read())
for arg in sys.argv[2:]:
    bank, path = arg.split("=")
    other = open(path, "rb").read()
    assert len(rom) == len(other) == 32768
    rom[int(bank) * 4096:(int(bank) + 1) * 4096] = other[6 * 4096:7 * 4096]
open(sys.argv[1], "wb").write(rom)
