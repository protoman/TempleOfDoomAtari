"""The forest: bushes, the five stones, the temple door, what is saved and when, the man."""
from common import Emu, check, continue_in, press_start, village_key
e = None
def S(n, i=0): return e.sym[n] - 0x80 + i
def v(n, i=0): return e.ram[S(n, i)]
def poke(n, x, i=0): e.ram[S(n, i)] = x
def run(n, *k):
    for _ in range(n): e.frame(*k)
def place(x, y):
    for n, a in (("px", x), ("opx", x), ("py", y), ("opy", y)): poke(n, a)
def clear():
    for i in range(1, 8): poke("fid", 0, i)
def settle():
    for _ in range(400):
        run(1)
        if not v("saveStep"): break
    run(100)
def go(room):
    if room < 16: clear(); poke("room", room + 4); place(77, 0)
    else: clear(); poke("room", room - 4); place(77, 144)
    for _ in range(90):
        run(1)
        if v("room") == room: break
    place(77, 30); run(8)
    assert v("room") == room, (room, v("room"))
lens = {}
def look(name):
    run(4); ls = set()
    for _ in range(8):
        e.frame(); ls.add(e.frames[-1][0])
    lens[name] = sorted(ls); e.image(f"shots/{name}.png")
bushes = []
for l in open("gen/bush.inc"):
    if ".byte" in l: bushes.append([int(x) for x in l.split(".byte")[1].split(",")])
def middle(b):                  # player position whose middle is in bush b (0..27)
    x0, x1, y0, y1 = bushes[b // 4 * 2 + (b % 4) // 2]
    if b & 1: x0, x1 = 159 - x1, 159 - x0
    return (x0 + x1) // 2 - 3, (y0 + y1) // 2 - 8
e = continue_in(village_key(), 4, 76, 72)
a = e.sym["grace"] - 0x80 + 1
for i in range(a, 0x78): e.ram[i] = 0xA7
poke("face", v("face") | 4)
for r in range(12, 20):
    go(r); look(f"forest{r-11}")
check("all eight rooms: 262 lines", all(x == [262] for x in lens.values()), lens)

go(13)
x0, x1, y0, y1 = bushes[2]
place(x0 - 9, y0 + 8); run(6); start = v("px")
run(16, "right")
check("he walks into a bush like it is not there", v("px") >= start + 14, (start, v("px")))
poke("stones", 0); poke("seed", 0); run(3)
check("the hiding places are decided on entering", v("seed") != 0, v("seed"))
place(*middle(5)); run(1); e.image("shots/under.png")
place(30, 72); run(5); place(12, 40); run(5); run(60, "left")
check("a wall is still a wall", v("px") >= 3 and v("room") == 13, (v("px"), v("room")))

seed = 0x5a
poke("seed", seed)
first = (seed >> 3) % 28 if (seed >> 3) < 28 else (seed >> 3) - 28
hides = [(first + i * [3, 5, 9, 11][seed & 3]) % 28 for i in range(5)]
check("five different bushes", len(set(hides)) == 5, hides)
poke("stones", 0)
empty = next(b for b in range(28) if b not in hides)
go(12 + empty // 4); poke("stones", 0); poke("seed", seed); place(*middle(empty)); run(12)
check("a bush with nothing under it gives nothing", v("stones") == 0, v("stones"))

go(19)
place(30, 100); run(6); place(32, 80); run(20)
check("door: without a stone the slot takes nothing", v("stones") >> 5 == 0 and v("gate") == 0, v("stones"))

for n, b in enumerate(hides[:3]):
    go(12 + b // 4); place(*middle(b)); run(6)
    check(f"stone {n+1} is found under bush {b}", bin(v("stones") & 31).count("1") == n + 1, bin(v("stones")))
    check(f"... without a GAME SAVED screen", v("saveStep") == 0, v("saveStep"))
    place(77, 30); settle()
check("... and they are no progress yet", v("prog") < 2 and e.key.mem[0x7E06] >> 4 < 2, (v("prog"), hex(e.key.mem[0x7E06])))
look("counter")
for n, b in enumerate(hides[3:], 4):
    go(12 + b // 4); place(*middle(b)); run(6)
    check(f"stone {n} is found under bush {b}", bin(v("stones") & 31).count("1") == n, bin(v("stones")))
    place(77, 30); settle()

go(19)
slots = [(32, 11), (50, 7), (76, 5), (102, 8), (120, 12)]
place(120, 12 * 8 - 4); run(12)
check("door: they go in from left to right (the last slot first does nothing)", v("stones") >> 5 == 0, v("stones") >> 5)
for k, (x, row) in enumerate(slots):
    place(x, row * 8 - 4); run(5)
    check(f"door: stone {k+1} goes in", v("stones") >> 5 == k + 1, v("stones") >> 5)
    if k == 2:
        place(77, 30); settle(); look("slots")
    place(77, 30); settle()
check("door: it is open", v("gate") == 1)
look("door_open")
check("... which is progress, not saved yet", v("prog") == 2 and e.key.mem[0x7E06] >> 4 < 2, (v("prog"), hex(e.key.mem[0x7E06])))
place(77, 118); run(5)
for _ in range(120):
    run(1, "down")
    if v("room") == 20: break
check("walking through it: the next area", v("room") == 20, (v("room"), v("px"), v("py")))
settle()
check("... and that is when it saves", e.key.mem[0x7E06] >> 4 == 2, hex(e.key.mem[0x7E06]))
mem = bytes(e.key.mem); old = e
e = Emu(savekey=True); e.key.mem[:] = mem
press_start(e); run(150)
check("power off, CONTINUE: in the next area, with the progress", v("room") == 20 and v("prog") == 2, (v("room"), v("prog")))
e = old
place(77, 8); run(5); run(80, "up")
check("inside, the door has shut behind him", v("room") == 20, v("room"))
poke("prog", 3); run(5)         # ... until the dinner is done (dinner.py plays that)
for _ in range(120):
    run(1, "up")
    if v("room") == 19: break
check("and back out", v("room") == 19, (v("room"), v("px"), v("py")))
run(12); check("the door is still open", v("gate") == 1)

go(16); run(10)
dl = {}
for l in open("gen/dialogid.inc"):
    if " = " in l: n, i = l.split(" = "); dl[int(i)] = n[4:].lower()
poke("fid", v("fid", 1) & 0x7f, 1); poke("msg", 0)
for _ in range(50):
    place(76, 72); run(1)
    if v("talk"): break
run(8); said = [dl.get(v("msg"))]; e.image("shots/npc1.png")
run(26); run(3, "fire"); run(10); said.append(dl.get(v("msg"))); e.image("shots/npc2.png")
run(26); run(3, "fire"); run(10)
check("the man in the bottom-left room, both pages", said == ["stones", "stones2"], said)
low = next((i for i in range(a, 0x80) if e.ram[i] != 0xA7), 0x80)
check("the stack never reached the variables", low > a, f"{low - a} bytes to spare")
