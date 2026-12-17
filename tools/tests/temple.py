"""Below the dinner room: the bells and the camera, the dark gallery, the idol and the ladder."""
import collections
from common import check, continue_in, village_key

BELL, GAL, RIT, DUN = 22, 23, 24, 25
key = village_key()


def at(n, inv=()):
    mem = bytearray(key)
    mem[0x7E06] = n << 4
    for i, item in enumerate(inv):
        mem[0x7E08 + i] = item
        mem[0x7E10 + 4 * (item - 1):0x7E14 + 4 * (item - 1)] = bytes((item, 0xFE, 0, 0))
    return mem


def arrive(mem, room, x=20, y=72):
    global e
    e = continue_in(mem, room, x, y)
    e.run(10)


def v(n, i=0): return e.ram[e.sym[n] - 0x80 + i]
def poke(n, x, i=0): e.ram[e.sym[n] - 0x80 + i] = x
def place(x, y):
    for n, a in (("px", x), ("opx", x), ("py", y), ("opy", y)): poke(n, a)
def objects(): return [(v("fid", i) & 0x1f, v("fx", i) + 24, v("fr", i)) for i in range(1, 8) if v("fid", i)]
def count(k): return sum(o[0] == k for o in objects())
def carried(): return [v("inv", i) & 15 for i in range(v("nInv"))]
def saved(): return e.key.mem[0x7E06] >> 4
def settle():
    for _ in range(400):
        e.frame()
        if not v("saveStep"): break
    e.run(100)
def walk(d, to, frames=150):
    for _ in range(frames):
        e.frame(d)
        if v("room") == to: break
    return v("room")
def frames_262(name, spots, dirs=("up", "down", "left", "right")):
    a = e.sym["grace"] - 0x80 + 1
    for i in range(a, 0x78): e.ram[i] = 0xA7
    lens = collections.Counter()
    for i in range(160):
        if i % 20 == 0: place(*spots[i // 20 % len(spots)])
        poke("hp", 1)
        e.frame(dirs[i // 7 % len(dirs)])
        lens[e.frames[-1][0]] += 1
    check(f"{name}: 262 lines", set(lens) == {262}, dict(lens))
    low = next((i for i in range(a, 0x80) if e.ram[i] != 0xA7), 0x80)
    check(f"{name}: the stack never reached the variables", low > a, f"{low - a} bytes to spare")


# ---- the bells
SPOTS = [(32, 20), (120, 36), (32, 108), (120, 124)]
def tune():
    return [(v("seed") >> i) & 3 for i in range(5)]
def listen():
    """wait for the room to finish playing; the bells that lit, in order"""
    heard, last = [], None
    for _ in range(200):            # a bell he rang himself may still be lit
        if not any(v("fid", i) & 0x40 for i in range(1, 8)): break
        e.frame()
    for _ in range(900):
        e.frame()
        lit = [v("fid", i) & 0x1f for i in range(1, 8) if v("fid", i) & 0x40 and 11 <= v("fid", i) & 0x1f <= 14]
        now = lit[0] - 11 if lit else None
        if now is not None and now != last: heard.append(now)
        last = now
        if not v("stones") & 0x80 and not lit: break
    return heard
def ring(b):
    place(76, 64); e.run(16)
    place(*SPOTS[b]); e.run(5)
    place(76, 64); e.run(30)

arrive(at(3), BELL, 76, 64)
check("four bells, no camera yet", sorted(o[0] for o in objects()) == [11, 12, 13, 14], objects())
check("the way on is shut", v("gate") == 0)
place(20, 136); e.run(3); place(77, 136); e.run(3)
check("... really shut", walk("down", GAL, 70) == BELL)
arrive(at(3), BELL, 76, 64)
e.image("shots/bells.png")
poke("stones", 0x80); poke("mk", 60, 3)     # from the top
for i in range(1, 8): poke("fid", v("fid", i) & 0xbf, i)
t = tune()
check("the room plays three notes", listen() == t[:3], t)
ring(t[0]); ring((t[1] + 1) % 4)
check("a wrong bell costs a heart", v("hp") >> 6 == 1, hex(v("hp")))
check("... and the round is played again", listen() == t[:3])
for b in t[:3]: ring(b)
check("three right: four notes next", listen() == t[:4], (t, hex(v("stones"))))
poke("face", v("face") | 1); e.run(3)
check("the flute asks for it again", v("stones") & 0x80 and listen() == t[:4])
for b in t[:4]: ring(b)
check("four right: five notes", listen() == t[:5], (t, hex(v("stones"))))
check("not done until the last one", v("prog") == 3)
for b in t[:4]: ring(b)
place(76, 30); e.run(16)
place(*SPOTS[t[4]]); e.run(5); place(20, 72)
check("five right: progress 4", v("prog") == 4)
settle()
check("... saved", saved() == 4)
check("... the way on is open", v("gate") == 1)
check("... and there is the camera", count(3) == 1, objects())
place(74, 9 * 8 - 6); e.run(8)
check("... to take", carried() == [3], (carried(), objects()))

arrive(at(4), BELL, 20, 72)
check("coming back without the camera: it is on the floor", count(3) == 1, objects())
arrive(at(4, [3]), BELL, 20, 72)
check("coming back with it: it is not", count(3) == 0 and carried() == [3], objects())
arrive(at(3), BELL, 76, 64)
listen(); poke("hp", 0x80); ring((tune()[0] + 1) % 4)
for _ in range(160):
    e.frame()
    if e.bank == 5: break
check("the third wrong bell is GAME OVER", e.bank == 5, e.bank)
e.run(40); e.run(5, "fire"); e.run(40)
check("... back at the jungle door, progress kept", (v("room"), v("hp"), v("prog")) == (19, 0, 3), (v("room"), hex(v("hp")), v("prog")))
arrive(at(3), BELL, 76, 64)
frames_262("bells", [(76, 64), (20, 100), (140, 70), (77, 30)])

# ---- the dark gallery
def brightness():
    e.frame(); f = e.frame()
    return f[1]
def use():
    e.run(6, "fire"); e.run(6)
arrive(at(4, [3]), GAL, 77, 8)
dark = brightness()
e.image("shots/gallery_dark.png")
check("five shots of film", v("stones") == 31, v("stones"))
use()
check("the camera flashes", v("mk", 3) > 0 and v("stones") == 15, (v("mk", 3), v("stones")))
lit = brightness()
check("... and the room is lit", lit != dark)
e.image("shots/gallery_flash.png")
e.run(60)
check("... for a moment", v("mk", 3) == 0)
for _ in range(4):
    use(); e.run(60)
check("five flashes and the film is out", v("stones") == 0)
use()
check("... no more", v("mk", 3) == 0)
for x, y, what in ((77, 30, "the first pit"), (20, 70, "the second, left"), (134, 70, "the second, right"), (77, 104, "the third")):
    poke("hp", 0); place(x, y); e.run(5)
    check(f"{what}: a heart, and back to the door", v("hp") >> 6 == 1 and (v("px"), v("py")) == (77, 8), (hex(v("hp")), v("px"), v("py")))
poke("hp", 0); e.run(5)
def go(d, cond):
    for _ in range(400):
        if cond(): return True
        e.frame(d)
        if v("hp") >> 6: return False
    return False
ok = (go("left", lambda: v("px") <= 14) and go("down", lambda: v("py") >= 48) and go("right", lambda: v("px") >= 77)
      and go("down", lambda: v("py") >= 88) and go("left", lambda: v("px") <= 14) and go("down", lambda: v("py") >= 132))
check("there is a way across, on foot", ok, (v("px"), v("py"), hex(v("hp"))))
e.run(6)
check("across: progress 5", v("prog") == 5)
settle()
check("... saved", saved() == 5)
place(20, 136); e.run(4); place(77, 136); e.run(6)
check("on to the ritual room", walk("down", RIT, 120) == RIT, (v("room"), v("px"), v("py")))
e.run(20)
check("and back up to the gallery", walk("up", GAL, 120) == GAL, (v("room"), v("px"), v("py")))
arrive(at(4), GAL, 77, 8)
poke("hp", 0x80); place(77, 30)
for _ in range(160):
    e.frame()
    if e.bank == 5: break
check("the third fall is GAME OVER", e.bank == 5, e.bank)
arrive(at(4, [3]), GAL, 77, 8)
frames_262("gallery", [(14, 10), (14, 46), (77, 48), (14, 120)], ("left", "right"))

# ---- the idol and the ladder
arrive(at(5), RIT, 20, 20)
check("the idol is on its altar", objects() == [(15, 76, 7)], objects())
check("the altar is whole", v("gate") == 0)
e.image("shots/ritual.png")
place(77, 30); e.run(3)
for _ in range(60):
    e.frame("down")
    if v("prog") == 6: break
check("walking up to it takes it: progress 6", v("prog") == 6, (v("px"), v("py")))
place(20, 120)
settle()
check("... saved", saved() == 6)
check("... the idol is gone and there is a ladder", sorted(objects()) == [(16, 76, 9), (16, 76, 10), (16, 76, 11)], objects())
e.image("shots/ladder.png")
place(77, 30); e.run(3)
check("down the ladder", walk("down", DUN, 120) == DUN, (v("room"), v("px"), v("py")))
e.run(20)
check("... into the dungeon, beside it", v("room") == DUN and v("px") == 32 and abs(v("py") - 72) < 3 and count(16) == 3, (v("room"), v("px"), v("py"), objects()))
e.run(40)
check("... and he stays there", v("room") == DUN)
place(77, 110); e.run(3)
check("and up again", walk("up", RIT, 120) == RIT, (v("room"), v("px"), v("py")))
e.run(40)
check("... beside it, in the ritual room", v("room") == RIT and v("px") == 32 and abs(v("py") - 72) < 3, (v("room"), v("px"), v("py")))
arrive(at(6), RIT, 20, 20)
check("another day: the ladder is still there", count(16) == 3 and count(15) == 0, objects())
frames_262("ritual", [(20, 20), (32, 72), (140, 130), (20, 130)], ("left", "right"))
arrive(at(6), DUN, 20, 20)
frames_262("dungeon", [(20, 20), (32, 72), (140, 130), (20, 130)], ("left", "right"))
