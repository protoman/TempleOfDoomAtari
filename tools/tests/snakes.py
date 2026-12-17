"""The forest's snakes: how they move, what they do to him and what he does to them."""
import collections as C
from common import check, continue_in, village_key
e = continue_in(village_key(), 13)
S = lambda n, i=0: e.sym[n] - 0x80 + i
def v(n, i=0): return e.ram[S(n, i)]
def poke(n, x, i=0): e.ram[S(n, i)] = x
def place(x, y):
    for n, a in (("px", x), ("opx", x), ("py", y), ("opy", y)): poke(n, a)
a = e.sym["grace"] - 0x80 + 1
for i in range(a, 0x78): e.ram[i] = 0xA7
m = e.mpu; orig = e.step; pending = set(); ticks = []
wait_at = e.sym["OverscanTimed"] + 3
def step():
    if m.pc == wait_at and e.bank == 0 and "o" not in pending:
        pending.add("o"); t = e.read(0x284); ticks.append(t if t < 128 else t - 256)
    orig()
e.step = step
def body():
    if v("fid", 7) != 30: return []
    return [(7, 30, v("snakeX") + 24, v("snakeY"))]
def next_room():                 # out of the first room (no snakes there) by its right side
    place(153, 72)
    for _ in range(120):
        e.frame()
        if v("room") == 13: break
    place(12, 130); e.run(150)
def calm():                      # the snake far from coming, him out of the way
    poke("snakeY", 200); poke("hp", v("hp") & 0xC0)
    e.run(2)
def snake_at(row, x):
    poke("snakeX", x - 24); poke("snakeY", row * 8)
# ---- movement
place(12, 130)
snake_at(1, 70)
ys = []; xs_ = set(); lens = C.Counter(); poses = []
for f in range(200):
    e.frame(); lens[e.frames[-1][0]] += 1
    ys.append(v("snakeY")); xs_.add(v("snakeX")); poses.append(v("snakePose"))
d = [b_ - a_ for a_, b_ in zip(ys, ys[1:])]
check("it comes down one pixel at a time", set(d) == {0, 1}, sorted(set(d)))
check("... at about two pixels every three frames", 125 <= ys[-1] - ys[0] <= 136, ys[-1] - ys[0])
check("... straight down", len(xs_) == 1, xs_)
pd = {(b_ - a_) % 7 for a_, b_ in zip(poses, poses[1:]) if a_ != b_}
check("... its frames playing last to first", pd == {6}, pd)
# ---- out of the bottom, back in from the top elsewhere
xs = []
for k in range(12):
    poke("snakeY", 158); poke("frame", (100 - 2 * k) & 0xFE)
    for _ in range(12):
        e.frame()
        if v("snakeY") > 160: break
    check_y = v("snakeY"); xs.append(v("snakeX") + 24)
check("when it has left by the bottom it waits to come again from the top", check_y > 160, check_y)
check("... at a random x", len(set(xs)) >= 7, xs)
# ---- a bite
poke("hp", 0)
snake_at(9, 70); e.run(3)
_, _, sx, sr = body()[0]
place(sx, sr); e.run(3)
check("touching it costs a heart", v("hp") >> 6 == 1, hex(v("hp")))
for _ in range(50):
    b = body()
    if b: place(b[0][2], b[0][3])
    e.frame()
check("... only one: he blinks and can't be bitten again for a while", v("hp") >> 6 == 1, hex(v("hp")))
place(12, 130); poke("snakeY", 200); e.run(130)
check("... and that wears off", v("hp") == 0x40, hex(v("hp")))
# ---- flute
poke("face", v("face") | 1); poke("inv", 6, 0); poke("inv", 6, 1); poke("nInv", 2)
snake_at(9, 70); e.run(3)
for _ in range(40):
    b = body()
    if b: place(b[0][2], b[0][3])
    e.frame()
check("with the flute playing they don't bite", v("hp") >> 6 == 1, hex(v("hp")))
poke("face", v("face") & 0xFE); place(12, 130)
# ---- the whip
calm(); e.run(4)
snake_at(9, 70); e.run(3)
_, _, sx, sr = body()[0]
poke("shx", sx + 3); poke("shy", sr + 9); poke("shd", 0x81); poke("shn", 20); e.run(2)
check("a shot kills it", not body() and v("snakeY") > 160, (body(), hex(v("snakeY"))))
e.run(60)
# ---- game over
poke("stones", 0x07); poke("seed", 77); poke("hp", 0x80)
snake_at(9, 70); e.run(3)
_, _, sx, sr = body()[0]
place(sx, sr)
for _ in range(120):
    e.frame()
    if v("msg") and e.bank == 5: break
check("the third bite is GAME OVER", e.bank == 5 or v("hp") >= 0xC0, (e.bank, hex(v("hp"))))
e.run(40); e.run(5, "fire"); e.run(40)
check("... and the zone starts over: first room, three hearts, no stones", (v("room"), v("hp"), v("stones")) == (12, 0, 0), (v("room"), hex(v("hp")), hex(v("stones"))))
next_room()
poke("prog", 2); poke("stones", 0xBF); poke("hp", 0x80)
snake_at(9, 70); e.run(3)
_, _, sx, sr = body()[0]
place(sx, sr); e.run(120); e.run(40); e.run(5, "fire"); e.run(40)
check("with the door already open, it stays open", v("prog") == 2 and v("stones") == 0xBF and v("hp") == 0, (v("prog"), hex(v("stones")), hex(v("hp"))))
next_room()
# ---- frames and time, snake on screen, him moving about
e.run(30); ticks.clear(); lens.clear(); n = 0
dirs = [("right",), ("down",), ("left",), ("up",), ("left", "down"), ("right", "up")]
poke("face", v("face") | 1); poke("inv", 6, 0); poke("nInv", 1)
for y in range(24, 120, 19):
    for x in range(20, 136, 23):
        if v("snakeY") > 150: poke("snakeY", 20)
        place(x, y)
        r = v("room"); e.frame(*dirs[n % 6]); n += 1
        before = len(ticks); pending.clear(); e.frame(*dirs[n % 6]); n += 1
        if v("room") != r or v("talk") or v("saveStep"): del ticks[before:]; continue
        lens[e.frames[-1][0]] += 1
check("262 lines with a snake on screen and him moving", set(lens) == {262}, dict(lens))
check("time to spare in the busiest frame", ticks and min(ticks) > 0, f"{min(ticks) if ticks else None} ticks over {len(ticks)} frames")
low = next((i for i in range(a, 0x80) if e.ram[i] != 0xA7), 0x80)
check("the stack never reached the variables", low > a, f"{low - a} bytes to spare")
