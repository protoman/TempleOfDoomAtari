#!/usr/bin/env python3
"""splice.py rom second: bank 6 of `second` (the display assembled with the second set of maps) becomes bank 4 of `rom`."""
import sys
rom = bytearray(open(sys.argv[1], "rb").read())
second = open(sys.argv[2], "rb").read()
assert len(rom) == len(second) == 32768
rom[4 * 4096:5 * 4096] = second[6 * 4096:7 * 4096]
open(sys.argv[1], "wb").write(rom)
