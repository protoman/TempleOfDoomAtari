"""The temple's dinner room: shut doors, six lids, the key that opens the doors, the green beetle."""
import collections
from common import check, continue_in, village_key

DINNER, HALL, DOOR = 20, 27, 19
key = village_key()


def at_progress(n, mem=key):
    mem = bytearray(mem)
    mem[0x7E06] = n << 4
    return mem


def arrive(mem, x=20, y=72):
    global e
    e = continue_in(mem, DINNER, x, y)
    e.run(10)


def v(n, i=0): return e.ram[e.sym[n] - 0x80 + i]
def poke(n, x, i=0): e.ram[e.sym[n] - 0x80 + i] = x
def place(x, y):
    for n, a in (("px", x), ("opx", x), ("py", y), ("opy", y)): poke(n, a)
def objects(): return [(v("fid", i) & 0x1f, v("fx", i) + 24, v("fr", i)) for i in range(1, 8) if v("fid", i)]
def count(k): return sum(o[0] == k for o in objects())
def carried(): return [v("inv", i) & 15 for i in range(v("nInv"))]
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


ROWS = [5, 7, 9, 11, 13, 15]
def under(dish):
    b = e.rom[(e.sym["DishLay"] & 0xFFF) + (v("seed") & 15) * 3 + dish // 2]
    return (b >> 4 * (dish & 1)) & 3
def lift(dish):
    place(20, 72); e.run(4)
    place(40 if dish % 2 == 0 else 114, ROWS[dish] * 8 - 4)
    e.run(4)
    place(20 if dish % 2 == 0 else 140, 72); e.run(6)
def dish_with(kind): return next(d for d in range(6) if under(d) == kind)
def on_row(row): return next((o[0] for o in objects() if o[2] == row), None)


arrive(at_progress(2), 77, 4)
check("six covered dishes", count(30) == 6, objects())
check("the meal has both doors shut", v("gate") == 0)
check("... and he is inside them, even if he was saved in the doorway", v("py") == 8, v("py"))
e.run(20, "left")
check("... free to walk", v("px") < 65, (v("px"), v("py")))
place(77, 30); e.run(3)
check("... no way out at the top", walk("up", DOOR, 80) == DINNER)
place(20, 120); e.run(3); place(77, 120); e.run(3)
check("... nor at the bottom", walk("down", HALL, 80) == DINNER)
check("the dishes are laid one of 16 ways", v("seed") != 0)
check("one key, one beetle, two snakes, two empty", sorted(under(d) for d in range(6)) == [0, 0, 1, 1, 2, 3])
place(20, 72); f = e.frame(); f = e.frame()
check("no items: nothing is drawn where their icons go", not any(p for row in f[1][171:179] for p in row[50:110]))
e.image("shots/dinner.png")

d = dish_with(0); lift(d)
check("an empty one: just the plate", on_row(ROWS[d]) == 31 and v("hp") >> 6 == 0, (objects(), hex(v("hp"))))
check("... and only that lid came off", count(30) == 5)
d = dish_with(1); lift(d)
check("a snake: it shows, and costs a heart", on_row(ROWS[d]) == 10 and v("hp") >> 6 == 1, (objects(), hex(v("hp"))))
poke("face", v("face") | 1); poke("inv", 6); poke("nInv", 1)
second = [x for x in range(6) if under(x) == 1][1]
lift(second)
check("with the flute playing the other snake does not bite", on_row(ROWS[second]) == 10 and v("hp") >> 6 == 1, hex(v("hp")))
poke("face", v("face") & 0xFE); poke("nInv", 0)
d = dish_with(3); lift(d)
check("the beetle is under one", on_row(ROWS[d]) == 1 and not carried(), objects())
place(40 if d % 2 == 0 else 114, ROWS[d] * 8 - 4); e.run(6)
check("... and he can take it", carried() == [1], carried())
place(20, 72); e.run(4)
check("still shut, still progress 2", v("gate") == 0 and v("prog") == 2)
d = dish_with(2)
place(40 if d % 2 == 0 else 114, ROWS[d] * 8 - 4); e.run(4)
check("the key", on_row(ROWS[d]) == 9, objects())
check("... is progress 3, and the other lids are gone", v("prog") == 3 and count(30) == 0, (v("prog"), objects()))
settle()
check("... and it is saved", e.key.mem[0x7E06] >> 4 == 3, hex(e.key.mem[0x7E06]))
check("... the doors are open", v("gate") == 1)
done = bytes(e.key.mem)
place(20, 136); e.run(4); place(77, 136); e.run(8)
check("out at the bottom: the hall of idols", walk("down", HALL, 120) == HALL, (v("room"), v("px"), v("py")))
e.run(30)
check("and back up into the dinner room", walk("up", DINNER, 120) == DINNER, (v("room"), v("px"), v("py")))
e.run(90, "up")
check("... and walking straight up takes him to the table", v("px") == 77 and v("py") < 131, (v("px"), v("py")))
e.run(12); e.run(20, "left")
check("... free to walk there too", v("room") == DINNER and v("px") < 65, (v("px"), v("py")))

# coming back another day
arrive(at_progress(3))
check("the room stays done: no dishes, doors open", count(30) == 0 and v("gate") == 1, objects())
check("without the beetle, it is on the floor", objects() == [(1, 40, 17)], objects())
place(38, 17 * 8 - 6); e.run(8)
check("... to be picked up", carried() == [1], (carried(), objects()))
mem = at_progress(3)
mem[0x7E08] = 1
mem[0x7E10:0x7E14] = bytes((0x11, 0xFE, 0, 0))
arrive(mem)
check("with the beetle already, the floor is empty", carried() == [1] and not count(1), (carried(), objects()))

# a fresh shuffle each time
seeds = set()
for i in range(10):
    arrive(at_progress(2), 20, 40 + i * 7)
    e.run(i)
    poke("seed", 0); e.run(2)
    seeds.add(v("seed") & 15)
check("the dishes are laid differently from one visit to the next", len(seeds) >= 3, sorted(seeds))

# three bites
arrive(at_progress(2))
poke("hp", 0x80)
lift(dish_with(1))
for _ in range(120):
    e.frame()
    if e.bank == 5: break
check("the third bite is GAME OVER", e.bank == 5, e.bank)
e.run(40); e.run(5, "fire"); e.run(40)
check("... back at the jungle door, three hearts, progress kept", (v("room"), v("hp"), v("prog")) == (DOOR, 0, 2), (v("room"), hex(v("hp")), v("prog")))

# frame length, with the dishes and him moving among them
arrive(at_progress(2))
a = e.sym["grace"] - 0x80 + 1
for i in range(a, 0x78): e.ram[i] = 0xA7
lens = collections.Counter()
dirs = ["up", "down", "left", "right"]
for i in range(240):
    if i % 20 == 0: place((20, 140, 24, 136)[i // 20 % 4], 20 + i % 100)
    poke("hp", 1)
    e.frame(dirs[i // 7 % 4])
    lens[e.frames[-1][0]] += 1
check("262 lines", set(lens) == {262}, dict(lens))
low = next((i for i in range(a, 0x80) if e.ram[i] != 0xA7), 0x80)
check("the stack never reached the variables", low > a, f"{low - a} bytes to spare")
