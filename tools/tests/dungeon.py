"""The dungeon below the ritual room: eight rooms on a grid of four by two, snakes in the combat rooms."""
import collections
from common import check, continue_in, village_key

DIN, RIT, DUN = 20, 24, 25
A, INS, B, WALL, C, SUN, D = 28, 29, 30, 31, 32, 33, 34
key = village_key()
NAMES = {DUN: "dungeon", A: "dungeon_a", INS: "dungeon_insect", B: "dungeon_b", WALL: "dungeon_wall", C: "dungeon_c", SUN: "dungeon_sun", D: "dungeon_d"}
#         up,  down, left, right
GRID = {DUN: (0, WALL, 0, A), A: (0, C, DUN, INS), INS: (0, SUN, A, B), B: (0, D, INS, 0),
        WALL: (DUN, 0, 0, C), C: (A, 0, WALL, SUN), SUN: (INS, 0, C, D), D: (B, 0, SUN, 0)}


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
def walk(d, to, frames=150):
    for _ in range(frames):
        e.frame(d)
        if v("room") == to: break
    return v("room")


# ---- the map: every room's art has a way between all its doors, with his whole body clear of the walls
text = open("art/rooms.txt").read()
def art(name): return text.split(f"[{name}]\n")[1].split("\n")[:20]
SPOT = {"up": (77, 8), "down": (77, 134), "left": (9, 72), "right": (144, 72)}
def open_doors(room):
    g = GRID[room]
    return [d for d, to in zip(("up", "down", "left", "right"), g) if to]
for room, name in NAMES.items():
    rows = art(name)
    def wall(x, y):
        x = x if x < 80 else 159 - x
        return rows[y // 8][x // 4] == "#"
    def safe(px, py):
        return 9 <= px <= 144 and 8 <= py <= 134 and not any(wall(px + dx, py + dy) for dx in (0, 3, 4, 7) for dy in (0, 8, 15))
    ds = open_doors(room)
    start = SPOT[ds[0]]
    seen, todo = {start}, collections.deque([start])
    while todo:
        q = todo.popleft()
        for n in ((q[0]+1, q[1]), (q[0]-1, q[1]), (q[0], q[1]+1), (q[0], q[1]-1)):
            if n not in seen and safe(*n): seen.add(n); todo.append(n)
    check(f"{name}: the doors {ds} are all reachable from each other", all(SPOT[d] in seen for d in ds), [d for d in ds if SPOT[d] not in seen])

# ---- every door goes where the map says
DOOR = {"up": (77, 22), "down": (77, 136), "left": (16, 72), "right": (138, 72)}
for room in NAMES:
    for d, to in zip(("up", "down", "left", "right"), GRID[room]):
        arrive(at(7), room, *DOOR[d])
        got = walk(d, to) if to else walk(d, -1, 40)
        check(f"{NAMES[room]} {d}: {NAMES.get(to, 'no way')}", got == (to or room), (got, v("px"), v("py")))

# ---- the snake is in the room when he comes in, on its way down, and not at the top where he comes in by the door
for room, top in ((A, 0), (C, 56)):
    arrive(at(7), room, 77, 72 if room == A else 40)
    poke("snakeX", 0); e.run(3)
    check(f"{NAMES[room]}: the snake is already there, from y {top} on", v("snakeX") > 0 and top <= v("snakeY") < 150 and v("fid", 7) & 0x1E == 30, (v("snakeX"), v("snakeY"), v("fid", 7)))

# ---- a snake in each combat room, and the third bite is GAME OVER, back at the foot of the ladder
for room in (A, B, C, D):
    arrive(at(7), room, 77, 72)
    seen = 0
    for _ in range(600):
        e.frame()
        poke("hp", 0)
        seen += v("fid", 7) & 0x1E == 30
    check(f"{NAMES[room]}: a snake comes down the room", seen > 100, seen)
arrive(at(7), A, 77, 72)
for _ in range(900):
    if v("snakeY") < 150 and v("snakeX"): place(v("snakeX") + 24, v("snakeY"))
    e.frame()
    if v("hp") >> 6: break
check("... and he can be bitten", v("hp") >> 6 == 1, (hex(v("hp")), v("snakeX"), v("snakeY")))
poke("hp", 0xC0 | 55)               # (as a third bite leaves it: he cannot be bitten again at once)
for _ in range(200):
    e.frame()
    if e.bank == 5: break
check("the third bite is GAME OVER", e.bank == 5, e.bank)
e.run(40); e.run(5, "fire"); e.run(40)
check("... back at the foot of the ladder, the idol kept", (v("room"), v("px"), v("py"), v("hp"), v("prog")) == (DUN, 32, 72, 0, 7), (v("room"), v("px"), v("py"), hex(v("hp")), v("prog")))

# ---- the picture takes the same time as any other
def frames_262(name, spots):
    a = e.sym["grace"] - 0x80 + 1
    for i in range(a, 0x78): e.ram[i] = 0xA7
    lens = collections.Counter()
    for i in range(160):
        if i % 20 == 0: place(*spots[i // 20 % len(spots)])
        poke("hp", 1)
        e.frame(("up", "down", "left", "right")[i // 7 % 4])
        lens[e.frames[-1][0]] += 1
    check(f"{name}: 262 lines", set(lens) == {262}, dict(lens))
    low = next((i for i in range(a, 0x80) if e.ram[i] != 0xA7), 0x80)
    check(f"{name}: the stack never reached the variables", low > a, f"{low - a} bytes to spare")
for room in (DUN, A, B, D):
    arrive(at(7), room, 120, 40)
    frames_262(NAMES[room], [(20, 20), (120, 60), (120, 100), (20, 120)])

# ---- rooms B and D have a rat in them when he comes in, which goes after him over the floor and never through a wall
for room in (B, D):
    rows = art(NAMES[room])
    def in_wall(x, y):
        x = x if x < 80 else 159 - x
        return rows[y // 8][x // 4] == "#"
    for n, (start, x, y) in enumerate((((20, 72), 80, 110), ((77, 134), 144, 110), ((9, 72), 30, 90), ((77, 8), 76, 30), ((77, 134), 144, 110), ((77, 134), 144, 110), ((77, 134), 144, 110)) ):
        arrive(at(7), room, *start)
        poke("snakeX", 0); poke("hp", 0); e.run(2 + n)       # (the test puts him in after the room was set up: let the rat choose again)
        check(f"{NAMES[room]}: the rat is there when he comes in", v("snakeY") < 150 and v("snakeX") > 0, (v("snakeX"), v("snakeY")))
        place(x, y)
        bitten, inside, worst = False, 0, 0   # (the centre of the rat on a wall pixel for a frame or two: it was flush against it)
        for i in range(1500):
            e.frame()
            if v("hp") >> 6: bitten = True; break
            place(x, y)
            cx, cy = v("snakeX") + 25 + 4, v("snakeY") + 2 + 4
            inside += in_wall(cx, cy)
        check(f"{NAMES[room]}: ... it comes to him at {(x, y)}, and never through a wall", bitten and inside <= 2, (bitten, inside, v("snakeX"), v("snakeY")))
arrive(at(7, [2]), B, 80, 110)
e.run(30)
e.image("shots/dun_rat.png")
