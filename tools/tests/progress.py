"""How far the game has got (prog): what the SaveKey and the password keep of it, and what it opens."""
from common import Emu, check, continue_in, village_key

key = village_key()
check("reaching the village: no progress", key[0x7E06] >> 4 == 0, hex(key[0x7E06]))


def with_progress(n):
    mem = bytearray(key)
    mem[0x7E06] = n << 4
    return mem


def holes(e):
    return sum(e.ram[e.sym["fid"] - 0x80 + i] & 0x1F == 23 for i in range(1, 8))


e = continue_in(with_progress(0), 4)
check("the passage in the village is closed at 0", e["prog"] == 0 and not holes(e))
e = continue_in(with_progress(1), 4)
check("... and open at 1", e["prog"] == 1 and holes(e) == 1)
e = continue_in(with_progress(2), 19)
e.run(12)
check("the temple door is open at 2, with no stones saved", e["gate"] == 1, e["gate"])
e = continue_in(with_progress(1), 19)
e.run(12)
check("... and closed at 1", e["gate"] == 0, e["gate"])


# the password screens' encoder and decoder, called directly
e = Emu(savekey=False)
S = lambda n, i=0: e.sym[n] - 0x80 + i


def call(name):
    e.bank = 1
    m = e.mpu
    m.sp = 0xFD
    e.ram[0x7E], e.ram[0x7F] = 0x33, 0x12          # returns to $1234
    m.pc = e.sym[name]
    for _ in range(20000):
        if m.pc == 0x1234:
            return m.p & 1
        m.step()
    raise AssertionError(f"{name} did not return")


bad = []
codes = set()
for prog in range(8):
    for room, items in ((4, [2, 5, 6, 0]), (13, [4, 2, 6, 8]), (20, [0, 0, 0, 0]), (1, [7, 0, 0, 0])):
        e.ram[S("room")], e.ram[S("prog")] = room, prog
        for i, b in enumerate(items):
            e.ram[S("inv", i)] = b
        call("PwEncode")
        code = tuple(e.ram[S("rowItem", i)] for i in range(6))
        codes.add(code)
        e.ram[S("room")] = e.ram[S("prog")] = 0xEE
        carry = call("PwDecode")
        got = (e.ram[S("room")], e.ram[S("prog")], sorted(e.ram[S("inv", i)] & 15 for i in range(e.ram[S("nInv")])))
        if carry or got != (room, prog, sorted(x for x in items if x)):
            bad.append((room, prog, items, carry, got))
check("a password brings back the room, the items and the progress, 0 to 7", not bad, bad[:3])
check("... a different one each time", len(codes) == 32, len(codes))
typed = list(codes.pop())
typed[2] ^= 1
for i, b in enumerate(typed):
    e.ram[S("rowItem", i)] = b
carry = call("PwDecode")
check("a mistyped one is refused, and left as it was typed", carry and [e.ram[S("rowItem", i)] for i in range(6)] == typed)

# the title, which has a bank of its own now
e = Emu(savekey=True)
e.run(8)
lens, lit = set(), 0
for _ in range(60):
    f = e.frame()
    lens.add(f[0])
    lit = max(lit, sum(p != 0 for row in f[1] for p in row))
check("the title screen draws, 262 lines", lens == {262} and lit > 200, (sorted(lens), lit))
