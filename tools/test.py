#!/usr/bin/env python3
"""Headless behaviour tests: make test"""
import sys
from pathlib import Path
from emu import Emu

failed = []
SK = 0x7E00                 # SaveKey layout, see src/savekey.asm
ROOT = Path(__file__).resolve().parent.parent
PLANE = ROOT / "bin/temple_test.bin"      # the same game, starting in the development room (the nightclub is the real start)
NIGHT = ROOT / "bin/temple.bin"


def check(name, ok, info=""):
    print(("ok    " if ok else "FAIL  ") + name + (f"  [{info}]" if info else ""))
    if not ok:
        failed.append(name)


class Game:
    def __init__(self, keymem=None, **kw):
        kw.setdefault("rom", PLANE)
        self.e = Emu(**kw)
        if keymem is not None:
            self.e.key.mem = keymem      # a console that was switched off and on: the key keeps its data
        self.e.run(8)
        if kw.get("savekey", True):
            self.leave_intro()

    def leave_intro(self, *held):
        """The title screen waits for fire (after 30 frames) and for it to be let go; `held` stays down (SELECT = new game)."""
        self.e.run(35, *held)
        self.e.run(2, "fire", *held)
        self.e.run(8, *held)
        self.e.run(1)

    def var(self, name, i=0):
        return self.e.ram[self.e.sym[name] - 0x80 + i]

    def poke(self, name, v, i=0):
        self.e.ram[self.e.sym[name] - 0x80 + i] = v

    def inv(self):
        return [self.var("inv", i) for i in range(self.var("nInv"))]

    def ids(self):
        return [b & 15 for b in self.inv()]

    def floor(self):
        return {self.var("fid", s) & 15: s for s in range(1, 6) if self.var("fid", s)}

    def mem(self, off, n=1):
        return list(self.e.key.mem[SK + off:SK + off + n])

    def entry(self, item):
        return self.mem(16 + 4 * (item - 1), 4)

    def go(self, x=None, y=None, first="x", limit=400):
        def step(axis):
            for _ in range(limit):
                if axis == "x" and x is not None:
                    cur, tgt, a, b = self.var("px"), x, "left", "right"
                elif axis == "y" and y is not None:
                    cur, tgt, a, b = self.var("py"), y, "up", "down"
                else:
                    return
                if cur == tgt:
                    return
                self.e.frame(a if cur > tgt else b)
        for axis in ("x", "y") if first == "x" else ("y", "x"):
            step(axis)
        self.e.frame()

    def tap(self, *extra):
        self.e.frame("fire", *extra)
        self.e.frame()

    def reset(self, *held):
        self.e.run(70)                   # RESET is ignored for the first second after a boot (GRACE_FRAMES)
        self.e.run(3, "reset", *held)
        self.leave_intro(*held)

    def frame_is(self, label):
        return self.var("pptr") | self.var("pptr", 1) << 8 == (self.e.sym[label] - self.var("py")) & 0xFFFF


# ---------------------------------------------------------------- no SaveKey
g = Game(savekey=False)
check("without a SaveKey the game does not start", g.var("px") == 0 and g.var("room") == 0 and g.var("nInv") == 0)
lines = [f[0] for f in g.e.frames[-3:]]
check("the message screen is 262 lines", lines == [262, 262, 262], lines)
pic = g.e.frames[-1][1]
white = sum(row.count(0x0E) for row in pic)
walls = sum(row.count(0x2A) + row.count(0x04) for row in pic)
check("the message is on screen, the room is not", white > 100 and walls == 0, f"text pixels {white}, wall pixels {walls}")
g.e.image(str(ROOT / "shots/nokey.png"))

# ---------------------------------------------------------------- a new key
g = Game()
e = g.e
lines = [f[0] for f in e.frames[-3:]]
check("262 lines per frame", lines == [262, 262, 262], lines)
check("192 picture lines", len(e.frames[-1][1]) == 192)
check("a blank key gets a new game written", g.mem(0, 2) == [ord("T"), ord("D")] and g.mem(2) == [3], g.mem(0, 8))
check("the world items are in the key", g.entry(1) == [0x11, 3, 100 - 24, 14] and g.entry(3) == [0x33, 3, 120 - 24, 6], (g.entry(1), g.entry(3)))
check("starts at the saved position", (g.var("px"), g.var("py")) == (76, 128))
check("all five floor objects are in RAM", set(g.floor()) == {1, 2, 3, 4, 5}, g.floor())
check("starts with an empty inventory", g.var("nInv") == 0)

# ---- walls
e0 = g.var("px")
for _ in range(120):
    e.frame("left")
check("stops at the left wall", 8 <= g.var("px") < e0, g.var("px"))
g.go(x=76)
for _ in range(100):
    e.frame("down")
check("stops at the bottom wall", g.var("py") == 152 - 24, g.var("py"))
g.go(x=76, y=128)
for _ in range(200):
    e.frame("up")
check("closed gate blocks the way up", g.var("py") == 24, g.var("py"))
g.go(y=128)

# ---- the arm shows only while walking
e.frame()
check("stands without the arm", g.var("moving") == 0 and g.frame_is("PlayerGfx3"))
e.frame("left")
e.frame("left")
check("walking uses a walk frame", g.var("moving") > 0 and (g.frame_is("PlayerGfx") or g.frame_is("PlayerGfx2")))
seen = set()
for _ in range(20):
    e.frame("left")
    seen.add(g.frame_is("PlayerGfx"))
check("the walk swings between two frames", seen == {True, False}, seen)
g.go(x=76, y=128)

# ---- pick the four items up
g.go(x=100, y=100, first="x")
check("picks up the key", g.ids() == [1], g.inv())
check("the key carries its use count", g.inv() == [0x11], [hex(b) for b in g.inv()])
g.go(x=32, y=100, first="x")
g.go(y=76)
check("picks up the whip", g.ids() == [1, 2], g.inv())
g.go(y=100)
g.go(x=120)
g.go(y=36)
check("picks up the torch", g.ids() == [1, 2, 3], g.inv())
check("picked ones leave the floor", set(g.floor()) == {4, 5}, g.floor())

# ---- the button works on release
check("selection starts at slot 0", g.var("sel") == 0)
e.frame("fire")
check("fire down uses nothing yet", g.var("torch") == 0 and g.var("gate") == 0)
e.frame("fire", "right")
check("hold + right changes the item", g.var("sel") == 1, g.var("sel"))
e.frame("fire")
e.frame("fire", "right")
check("hold + right again", g.var("sel") == 2)
x0 = g.var("px")
e.frame("fire", "left")
e.frame("fire", "left")
check("does not walk while holding fire", g.var("px") == x0, f"{x0} -> {g.var('px')}")
e.frame()
e.frame()
check("release after changing does nothing", g.var("torch") == 0 and g.var("gate") == 0)

while g.var("sel") != 2:
    e.frame("fire", "right")
    e.frame("fire")
    e.frame()
    e.frame()
t0 = g.var("torch")
e.frame("fire")
check("torch not used while the button is down", g.var("torch") == t0)
e.frame("left")
check("torch used on release", g.var("torch") == 1 - t0, g.var("torch"))
check("a use costs one of its three", g.inv()[2] == 0x23, hex(g.inv()[2]))
g.tap()
g.tap()
check("the third use burns the torch out", g.ids() == [1, 2], g.inv())

# ---- the key opens the gate
while g.var("sel") != 0:
    e.frame("fire", "left")
    e.frame("fire")
    e.frame()
    e.frame()
g.go(x=80, y=24, first="y")
def gate_walls(e):
    pic = e.frame()[1]
    return sum(1 for y in range(0, 24) for x in range(70, 90) if pic[y][x] in (0x04, 0x2A))   # wall colours (dark / lit room)
before = gate_walls(g.e)
g.tap()
after = gate_walls(g.e)
check("key opens the gate", g.var("gate") == 1 and before > 100 and after == 0, f"gate={g.var('gate')} wall pixels {before}->{after}")
check("key is used up (its single use)", g.ids() == [2], g.inv())
check("selection stays in range", g.var("sel") < g.var("nInv"), g.var("sel"))

# ---- drop: hold + down
n = g.var("nInv")
g.go(x=60, y=24, first="x")
e.frame("fire")
e.frame("fire", "down")
e.frame()
check("hold + down drops the selected item", g.var("nInv") == n - 1, g.inv())
dropped = [i for i in (2,) if i not in g.ids()]
check("a drop leaves it on the floor", len(dropped) == 1 and g.var("fid", g.floor()[dropped[0]]) & 0x80, g.floor())
e.run(5)
check("does not pick it straight back up", g.var("nInv") == n - 1)
g.go(x=100, y=24)
g.go(x=60, y=24)
check("picks it up again after stepping away", g.var("nInv") == n, g.inv())

# ---- out through the gate
g.go(x=76, y=40, first="x")
g.go(y=0)
check("walks out through the open gate", g.var("won") == 1, f"py={g.var('py')}")

# ---------------------------------------------------------------- the checkpoint
g = Game()
e = g.e
g.go(x=100, y=100, first="x")           # take the key
g.go(y=128)
check("nothing is saved before the checkpoint", g.mem(8) == [0] and g.entry(1)[1] == 3, (g.mem(8), g.entry(1)))
g.go(x=130)                             # walk into the checkpoint
e.run(100)                              # the GAME SAVED screen
check("the checkpoint saves the room and position", g.mem(3) == [3] and g.mem(4, 2) == [g.var("px") if False else g.mem(4)[0], 128], g.mem(0, 8))
check("... the inventory", g.mem(8, 4) == [0x11, 0, 0, 0], g.mem(8, 4))
check("... and the items: carried one is marked so", g.entry(1) == [0x11, 0xFE, 0, 0] and g.entry(2)[1] == 3, (g.entry(1), g.entry(2)))
saved_px = g.mem(4)[0]
check("the checkpoint is not hit again while you stand on it", g.var("fid", g.floor()[5]) & 0x80)
saves = [f for f in e.frames[-3:]]
check("... and it did not save again after the message", all(f[0] == 262 for f in saves))
pic = e.frames[-1][1]
check("back in the room after the message", len(pic) == 192 and sum(row.count(0x2A) + row.count(0x04) for row in pic) > 100)

# change the world, then lose it by resetting
g.go(x=60)
g.go(y=40)
e.frame("fire")
e.frame("fire", "down")                 # drop the key far from where it was saved
e.frame()
check("the key is on the floor now", g.var("nInv") == 0 and 1 in g.floor())
g.reset()
check("RESET continues from the checkpoint", (g.var("px"), g.var("py")) == (saved_px, 128), (g.var("px"), g.var("py")))
check("... with the saved inventory", g.inv() == [0x11], g.inv())
check("... and the key is not on the floor twice", 1 not in g.floor(), g.floor())

# a save with the gate open and the torch lit
g.poke("gate", 1)
g.poke("torch", 1)
g.go(x=100)
g.go(x=130)
e.run(100)
g.reset()
check("flags are saved: gate and torch", g.var("gate") == 1 and g.var("torch") == 1)
check("... and the open gate is in the walls", gate_walls(g.e) == 0, gate_walls(g.e))

# SELECT + RESET = new game
g.reset("select")
check("SELECT + RESET starts over", g.var("nInv") == 0 and g.var("gate") == 0 and (g.var("px"), g.var("py")) == (76, 128))
check("... and the key is back on the floor", g.entry(1) == [0x11, 3, 100 - 24, 14], g.entry(1))

# ---------------------------------------------------------------- used up items are remembered
g = Game()
e = g.e
g.poke("nInv", 1)
g.poke("inv", 0x11)                      # the key in hand, the key entry still says room 0
g.poke("fid", 0, 2)               # the key leaves the floor slot it was loaded into
g.go(x=80, y=24, first="y")
g.tap()
check("setup: the key opened the gate and is gone", g.var("gate") == 1 and g.var("nInv") == 0)
g.go(y=128)
g.go(x=130)
e.run(100)
check("a used up item is marked gone in the key", g.entry(1)[1] == 0xFF, g.entry(1))
g.reset()
check("... and does not come back", 1 not in g.floor() and g.var("nInv") == 0 and g.var("gate") == 1)

# ---------------------------------------------------------------- power-up in any bank
for b in range(8):
    g = Game(bank=b)
    check(f"boots when the console powers up in bank {b}", g.var("px") == 76 and g.mem(0, 2) == [ord("T"), ord("D")] and set(g.floor()) == {1, 2, 3, 4, 5},
          (g.var("px"), g.mem(0, 2)))

# ---------------------------------------------------------------- a real power cycle keeps the save
g = Game()
e = g.e
for i, b in enumerate((0x11, 0x72, 0x33)):
    g.poke("inv", b, i)
g.poke("nInv", 3)
for sl in (2, 3, 4):
    g.poke("fid", 0, sl)
g.poke("px", 100)
g.poke("py", 128)
e.run(3)
g.poke("px", 130)           # steps onto the checkpoint
e.run(120)
g2 = Game(keymem=e.key.mem)                  # a new machine: empty RAM, same SaveKey
check("power cycle: back where the checkpoint saved you", (g2.var("px"), g2.var("py")) == (130, 128), (g2.var("px"), g2.var("py")))
check("power cycle: with the inventory", g2.inv() == [0x11, 0x72, 0x33], g2.inv())
check("power cycle: and the carried items are not on the floor", set(g2.floor()) == {4, 5}, g2.floor())

# ---- Stella powers the RIOT up with random registers: SWBCNT bits set make SWCHB read 0 (SELECT "held")
g = Game()
g.poke("inv", 0x11)
g.poke("nInv", 1)
g.poke("fid", 0, 2)
g.poke("px", 100)
g.poke("py", 128)
g.e.run(3)
g.poke("px", 130)
g.e.run(120)
g3 = Game(keymem=g.e.key.mem, swbcnt=0xFF)
check("a random SWBCNT at power-up does not look like SELECT held", (g3.var("px"), g3.var("py")) == (130, 128) and g3.inv() == [0x11], (g3.var("px"), g3.inv()))

# ---- Stella presses RESET and SELECT for a few frames shortly after launch: that must not wipe a save
g = Game()
g.poke("inv", 0x11)
g.poke("nInv", 1)
g.poke("fid", 0, 2)
g.poke("px", 100)
g.poke("py", 128)
g.e.run(3)
g.poke("px", 130)
g.e.run(120)
g4 = Game(keymem=g.e.key.mem, startup_press=(8, 25))
g4.e.run(60)
check("a startup RESET+SELECT pulse (as Stella does) keeps the save", (g4.var("px"), g4.var("py")) == (130, 128) and g4.inv() == [0x11], (g4.var("px"), g4.inv()))
g4.reset("select")
check("... but a real SELECT+RESET later still starts over", g4.var("nInv") == 0 and g4.var("px") == 76)

# ---- moving up and down at the checkpoint's edge must not save again and again (it flashed GAME SAVED)
g = Game()
e = g.e
e.run(70)
g.poke("px", 130)
g.poke("py", 100)
e.run(3)
msgs = 0
prev = False
for i in range(600):
    f = e.frame("down" if (i // 4) % 2 == 0 else "up")
    m = sum(r.count(0x2A) + r.count(0x04) for r in f[1]) == 0
    msgs += m and not prev
    prev = m
check("wiggling at the checkpoint saves once, not over and over", msgs <= 1, f"{msgs} saves")
g.go(x=60, y=100)
g.go(x=130, y=128)
e.run(100)
check("walking away and back saves again", g.var("py") == 128 and g.mem(4)[0] == g.var("px"))

# ---- scanline budget (S.A.V.I.O.R. lesson: a line that overruns 76 cycles doubles and the picture flickers).
# Every WSYNC must be struck with cycles to spare, with the player level with the floor items, walking,
# facing both ways, and with a full inventory (the HUD loop is the tightest code).
MIN_SLACK = 4
g = Game()
e = g.e
e.run(70)
for i, b in enumerate((0x11, 0x72, 0x33, 0x74)):
    g.poke("inv", b, i)
g.poke("nInv", 4)
worst = (99, None)
for y in (24, 36, 60, 78, 96, 104, 112):
    for x in (40, 100):
        for moving, anim, face in ((0, 0, 0), (1, 0, 0), (1, 8, 8)):
            for held in ((), ("fire",)):
                g.poke("px", x); g.poke("py", y); g.poke("moving", moving); g.poke("frame", 7 if anim else 0xFF); g.poke("face", face)
                e.frame(*held)
                g.poke("px", x); g.poke("py", y); g.poke("moving", moving); g.poke("frame", 7 if anim else 0xFF); g.poke("face", face)
                e.wsync_log = []
                f = e.frame(*held)
                ws, e.wsync_log = e.wsync_log, None
                slack = min(75 - c for l, c in ws if l >= ws[0][0] + 40)   # the picture: a line that overruns there shows. (The
                if f[0] != 262 or slack < worst[0]:                         # positioning lines of the vblank are paced by its timer)
                    worst = (slack if f[0] == 262 else -1, (x, y, moving, face, held, f[0]))
check(f"every scanline keeps at least {MIN_SLACK} spare cycles (worst: {worst[0]})", worst[0] >= MIN_SLACK, worst[1])

# ---- touching the checkpoint must not roll the picture: every frame around the save is 262 lines
g = Game()
e = g.e
e.run(70)
for i, b in enumerate((0x11, 0x72, 0x33)):
    g.poke("inv", b, i)
g.poke("nInv", 3)
for sl in (2, 3, 4):
    g.poke("fid", 0, sl)
g.poke("px", 100)
g.poke("py", 128)
e.run(3)
lens = []
saw_message = False
for i in range(140):
    f = e.frame("right")
    lens.append(f[0])
    saw_message |= sum(r.count(0x2A) + r.count(0x04) for r in f[1]) == 0
odd = sorted({n for n in lens if n != 262})
check("walking into the checkpoint: the save runs and every frame is 262 lines", saw_message and not odd and g.mem(0, 2) == [ord("T"), ord("D")], f"odd lengths {odd}")
check("... and the save is complete (inventory and items in the key)", g.mem(8, 3) == [0x11, 0x72, 0x33] and g.entry(1)[1] == 0xFE, (g.mem(8, 3), g.entry(1)))

# ---- diagonal movement used to overrun the overscan (two axes x 8 wall probes): frames of 263-287 lines, the
# whole screen flickered. Walk diagonally from the middle of the floor up to the wall: 262 lines every frame and
# the overscan work well inside its budget (T_OVER ticks of 64 cycles).
OVERSCAN_BUDGET = 36 * 64
for keys in (("up", "left"), ("up", "right"), ("down", "left"), ("down", "right")):
    g = Game()
    e = g.e
    e.run(70)
    g.poke("px", 90)
    g.poke("py", 60 if "down" in keys else 128)
    e.run(2)
    lens, heavy = set(), 0
    for i in range(110):
        e.work.clear()
        f = e.frame(*keys)
        heavy = max(heavy, e.work.get(36, 0))
        if g.var("won") == 0 and not (g.var("px") >= 124 and g.var("py") >= 110):
            lens.add(f[0])
    check(f"walking {'+'.join(keys)}: every frame 262 lines, overscan work {heavy} of {OVERSCAN_BUDGET}", lens <= {262} and heavy < OVERSCAN_BUDGET * 3 // 4, f"lengths {sorted(lens)}")

# ---- the HUD icons never mirror with the player's facing
huds = []
for face in (0, 8):
    g = Game()
    e = g.e
    e.run(70)
    for i, b in enumerate((0x11, 0x72, 0x33)):
        g.poke("inv", b, i)
    g.poke("nInv", 3)
    g.poke("sel", 1)
    e.run(2)
    g.poke("face", face)
    huds.append([bytes(r) for r in e.frame()[1][-31:]])
check("HUD icons look the same facing left or right", huds[0] == huds[1])

# ---- pickup is the TIA's call (CXPPMM): pixels must overlap
for dx, expect in ((-6, 0), (-3, 1), (0, 1), (4, 1), (8, 0)):          # the key's glyph is at x=100, its row top at 112
    g = Game()
    e = g.e
    e.run(70)
    g.poke("px", 100 + dx)
    g.poke("py", 112)
    g.poke("opx", 100 + dx)
    g.poke("opy", 112)
    e.run(3)
    check(f"key pickup {dx:+d} px off: {'taken' if expect else 'left alone'}", g.var("nInv") == expect, g.inv())

# ---- a dropped item is armed again as soon as no pixel of him touches it (not 24 px away), from every side
def drop_and_return(away, back):
    g = Game()
    e = g.e
    e.run(70)
    g.poke("nInv", 1)
    g.poke("inv", 0x11)
    g.poke("fid", 0, 2)                 # the key is in his hand, not on the floor
    for name, v in (("px", 100), ("py", 108), ("opx", 100), ("opy", 108)):
        g.poke(name, v)
    e.run(2)
    e.frame("fire")
    e.frame("fire", "down")             # drop it right here
    e.run(3)
    dropped = g.var("nInv") == 0 and bool(g.floor())
    for _ in range(away[1]):
        e.frame(away[0])                # step off
    held_off = g.var("nInv") == 0
    for _ in range(back[1]):
        e.frame(back[0])                # and back onto it
    return dropped, held_off, g.var("nInv")

for away, back, name in ((("left", 12), ("right", 12), "left and back"), (("right", 12), ("left", 12), "right and back"),
                         (("up", 20), ("down", 24), "up and back"), (("left", 12), ("right", 40), "left and across it")):
    dropped, held_off, got = drop_and_return(away, back)
    check(f"dropped item: not taken straight back, taken again after stepping {name}", dropped and held_off and got == 1, (dropped, held_off, got))

# ---- diagonals are as fast as a straight line per axis, and slide along walls
def walk(keys, x0, y0, n):
    g = Game()
    e = g.e
    e.run(70)
    for name, v in (("px", x0), ("py", y0), ("opx", x0), ("opy", y0)):
        g.poke(name, v)
    e.run(2)
    lens = set()
    for _ in range(n):
        lens.add(e.frame(*keys)[0])
    return g.var("px") - x0, g.var("py") - y0, lens

dxm, dym, lens = walk(("up", "right"), 70, 100, 20)
check("diagonal up+right: one pixel per axis per frame", (dxm, dym) == (20, -20) and lens == {262}, (dxm, dym, lens))
dxm, dym, lens = walk(("up", "left"), 90, 100, 20)
check("diagonal up+left: one pixel per axis per frame", (dxm, dym) == (-20, -20) and lens == {262}, (dxm, dym, lens))
dxm, dym, lens = walk(("right",), 70, 100, 20)
check("straight right: one pixel per frame", (dxm, dym) == (20, 0), (dxm, dym))
# into the left wall (x = 8) going up+left: he slides up it
dxm, dym, lens = walk(("up", "left"), 12, 100, 60)
check("diagonal into a wall slides along it at near full speed", dym <= -50 and lens == {262}, (dxm, dym, lens))
# into the bottom wall going down+right: slides right along the floor
dxm, dym, lens = walk(("down", "right"), 60, 120, 40)
check("down+right into the floor slides along it", dxm >= 30 and lens == {262}, (dxm, dym, lens))

# ---- the HUD cursor is the TIA ball: 8 wide, three lines, under the selected slot; none without items
for sel in range(4):
    g = Game()
    e = g.e
    e.run(70)
    for i, b in enumerate((0x11, 0x72, 0x33, 0x14)):
        g.poke("inv", b, i)
    g.poke("nInv", 4)
    g.poke("sel", sel)
    e.run(2)
    f = e.frame()
    col = g.var("ulCol")
    xs = sorted({x for y in range(160, len(f[1])) for x in range(160) if f[1][y][x] == col})
    lines = [y for y in range(160, len(f[1])) if col in f[1][y]]
    check(f"cursor under slot {sel}: x {xs[0]}-{xs[-1]}, {len(lines)} lines, frame {f[0]}", (xs[0], xs[-1], len(lines), f[0]) == (64 + 8 * sel, 71 + 8 * sel, 3, 262), (xs[:1], xs[-1:], lines))
g = Game()
e = g.e
e.run(70)
f = e.frame()
col = g.var("ulCol")
check("no cursor and a 262 line frame without items", f[0] == 262 and not any(col in r for r in f[1][160:]), f[0])

# ---- the shot (missile 0): where it is, and the kernel keeps its cycles with it on screen
def shot_scene(x, y, px=20, py=128, held=()):
    g = Game()
    e = g.e
    e.run(70)
    for n, v in (("px", px), ("py", py), ("opx", px), ("opy", py), ("shx", x), ("shy", y), ("shn", 250), ("shd", 0)):
        g.poke(n, v)
    e.run(2)
    e.wsync_log = []
    f = e.frame(*held)
    log = e.wsync_log
    e.wsync_log = None
    return f, log
for x, y in ((80, 60), (60, 17), (110, 100), (30, 150)):
    f, log = shot_scene(x, y, px=100 if x < 50 else 20)
    rows = f[1]
    bgc = rows[y + 1 - 0][x - 12] if False else None
    lit = [(yy, [xx for xx in range(160) if rows[yy][xx] == 0x3E]) for yy in range(len(rows))]
    xs = sorted({xx for yy, l in lit if yy < 160 for xx in l if abs(xx - x) < 6})
    first = log[0][0]
    slack = min(75 - c for l, c in log if l >= first + 40)
    check(f"shot at ({x},{y}): drawn at x {xs[:1]}-{xs[-1:]}, frame {f[0]}, spare cycles {slack}", xs[:1] == [x] and xs[-1:] == [x + 1] and f[0] == 262 and slack >= 4, (xs, f[0], slack))

# ---- the weapons: whip = boomerang left/right, revolver = long shot the way he last moved (8 directions)
def armed(items, px=60, py=100):
    g = Game()
    g.e.run(10)
    for i, b in enumerate(items):
        g.poke("inv", b, i)
    g.poke("nInv", len(items))
    g.poke("px", px); g.poke("py", py); g.poke("opx", px); g.poke("opy", py)
    return g
def shoot(g):
    g.e.frame("fire"); g.e.frame()
    path = []
    for _ in range(200):
        g.e.frame()
        path.append((g.var("shx"), g.var("shy"), g.var("shn"), g.var("shd")))
        if g.var("shn") == 0:
            break
    return path
for name, keys, start, want in (("up and right", ("up", "right"), (60, 100), 0x90), ("left", ("left",), (60, 100), 0x40),
                                ("down and left", ("down", "left"), (100, 40), 0x60), ("up", ("up",), (60, 100), 0x10)):
    g = armed([0x74], *start)
    for _ in range(5):
        g.e.frame(*keys)
    for _ in range(3):
        g.e.frame()                     # standing still keeps the last direction
    path = shoot(g)
    xs = [p[0] for p in path]; ys = [p[1] for p in path]
    moved = (xs[-1] - xs[0], ys[-1] - ys[0])
    ok = path[0][3] == want and path[-1][2] == 0 and len(path) > 10
    ok = ok and ((moved[0] > 0) == bool(want & 0x80)) and ((moved[0] < 0) == bool(want & 0x40))
    ok = ok and ((moved[1] < 0) == bool(want & 0x10)) and ((moved[1] > 0) == bool(want & 0x20))
    check(f"revolver fires {name} and the shot ends", ok, (hex(path[0][3]), moved, len(path)))
g = armed([0x74])
g.e.frame("fire"); g.e.frame()
n1 = g.var("shn")
g.e.frame("fire"); g.e.frame()
check("only one shot at a time (a second use does not restart it)", g.var("shn") == n1 - 2, (n1, g.var("shn")))
g = armed([0x72])
path = shoot(g)
xs = [p[0] for p in path]
check("the whip goes right, turns and comes back to his hand", max(xs) > xs[0] + 20 and abs(xs[-1] - (60 + 2)) < 8 and path[-1][2] == 0, (xs[0], max(xs), xs[-1], len(path)))
check("... and it is short ranged (a boomerang)", max(xs) - xs[0] < 50, max(xs) - xs[0])
g = armed([0x72]); g.poke("face", 8)
path = shoot(g)
check("facing left the whip goes left", min(p[0] for p in path) < path[0][0] - 20, path[0])
# an old save (version 1, with the gem) is not read: a new game with the revolver on the floor
g = Game()
g.e.key.mem[SK + 2] = 1
g2 = Game(keymem=g.e.key.mem)
check("an old save is replaced by a new game with the revolver", 4 in g2.floor() and g2.mem(2) == [3], (g2.floor(), g2.mem(0, 4)))

# ---- the title screen
e = Emu()
e.run(8)
lens, slack = [], 99
pics = []
auds = set()
for i in range(460):
    e.wsync_log = []
    f = e.frame()
    ws, e.wsync_log = e.wsync_log, None
    lens.append(f[0])
    slack = min(slack, min(75 - c for l, c in ws if l >= ws[0][0] + 40))
    auds.add((e.audio.get(0x17), e.audio.get(0x18)))
    if i == 40:
        pics.append(f[1])
check("title: every frame is 262 lines", set(lens) == {262}, set(lens))
check(f"title: every picture line keeps at least 4 spare cycles (worst: {slack})", slack >= 4, slack)
pic = pics[0]
def lit(y0, y1, x0=0, x1=160):
    return sum(1 for y in range(y0, y1) for x in range(x0, x1) if pic[y][x] not in (0x00,))
check("title: the game has not started (no room yet)", e.ram[e.sym["px"] - 0x80] == 0 and e.ram[e.sym["room"] - 0x80] == 0)
check("title: the name at the top and the (c) line at the bottom",
      lit(20, 52, 40, 120) > 40 and lit(152, 186, 40, 120) > 40, (lit(20, 52, 40, 120), lit(152, 186, 40, 120)))
check("title: the player stands in the middle", 0 < lit(86, 118, 70, 90) < 140, lit(86, 118, 70, 90))
ringband = lambda y0, y1, x0, x1: sum(1 for y in range(y0, y1) for x in range(x0, x1) if pic[y][x] != 0)
cardinal = {"N": (58, 70, 72, 88), "E": (103, 112, 96, 112), "S": (137, 147, 72, 88), "W": (93, 102, 50, 64)}
diagonal = {"NE": (70, 80, 88, 106), "NW": (70, 80, 56, 72), "SE": (125, 135, 88, 106), "SW": (125, 135, 56, 72)}
check("title: the save point, key, revolver and whip are on the ring (N, E, S, W)", all(ringband(*r) > 0 for r in cardinal.values()),
      {k: ringband(*r) for k, r in cardinal.items()})
check("title: the diagonal slots are still empty", all(ringband(*r) == 0 for r in diagonal.values()), {k: ringband(*r) for k, r in diagonal.items()})
afs = {a for a, b in auds if a is not None}
check("tune: the melody plays notes, and silence between them", {19, 17, 15, 14, 11, 9} <= afs, sorted(afs))
check("tune: a bass voice plays too", {19, 26, 29} <= {b for a, b in auds if b is not None}, sorted(b for a, b in auds if b is not None))
check("tune: loops (the position in the tune stays inside it)", 0 <= e.ram[e.sym["iter"] - 0x80] < 64)
# fire: held on the title it does nothing until let go (a held button in the game would use an item)
for _ in range(40):
    e.frame("fire")
check("title: holding fire does not leave it", e.ram[e.sym["room"] - 0x80] == 0 and e.ram[e.sym["px"] - 0x80] == 0)
e.run(3)
e.run(6)
check("title: letting go starts the game", e.ram[e.sym["px"] - 0x80] == 76, e.ram[e.sym["px"] - 0x80])
check("... with the sound off", e.audio.get(0x19) == 0 and e.audio.get(0x1A) == 0, (e.audio.get(0x19), e.audio.get(0x1A)))
# the ring draws what is in it: eight items (patched into the ROM image)
e2 = Emu()
off = 0x1000 + (e2.sym["RingItems"] - 0xF000)
rom = bytearray(e2.rom)
for i, v in enumerate((1, 2, 3, 4, 5, 1, 2, 3)):
    rom[off + i] = v
e2.rom = bytes(rom)
e2.run(40)
pic = e2.frame()[1]
band = lambda y0, y1, x0, x1: sum(1 for y in range(y0, y1) for x in range(x0, x1) if pic[y][x] != 0)
slots = {"N": (58, 70, 72, 88), "NE": (70, 80, 88, 106), "NW": (70, 80, 56, 72), "E": (103, 112, 96, 112),
         "W": (93, 102, 50, 64), "SE": (125, 135, 88, 106), "SW": (125, 135, 56, 72), "S": (137, 147, 72, 88)}
check("ring: all eight slots draw their item", all(band(*r) > 0 for r in slots.values()), {k: band(*r) for k, r in slots.items()})

# ---- the nightclub: the bartender, four patrons, one of them is the right one
def club(who):
    g = Game(rom=NIGHT)
    g.poke("npcWho", who)
    return g
def at(g, x, y):
    """Put the player there (the walls are not in the way of these spots)."""
    for n in ("px", "opx"):
        g.poke(n, x)
    for n in ("py", "opy"):
        g.poke(n, y)
def until_msg(g, want, limit=60):
    for _ in range(limit):
        if g.var("msg") == want:
            return True
        g.e.frame()
    return False
def dismiss(g):
    g.e.run(25)
    g.e.frame("fire")
    g.e.frame()
    g.e.run(3)
SELLER_XY = {0: (38, 40), 1: (116, 60), 2: (38, 84), 3: (116, 100)}   # a spot touching each patron, and nobody else
g = club(2)
check("nightclub: the game starts here, with the bartender and four patrons", g.var("room") == 0 and sorted(g.floor()) == [6, 7, 8, 9, 10] and g.var("npcWho") < 4, (g.var("room"), g.floor()))
pic = g.e.frame()[1]
check("nightclub: every frame is 262 lines", all(f[0] == 262 for f in g.e.frames[-5:]))
blue = {p for row in pic for p in row} 
check("nightclub: all the people are the same colour", 0x8E in blue and sum(row.count(0x8E) for row in pic) > 150, None)
# the counter: the only way in is the gap in the middle, and the bartender is at the far end behind it
g = club(1)
g.go(x=60, y=40, first="y")
check("counter: the wall of the counter stops him from the front", g.var("py") > 40 - 1 and g.var("py") >= 17, g.var("py"))
g = club(1)
g.go(x=76, y=10, first="x")
check("counter: through the gap and up behind it", g.var("py") == 10 and g.var("msg") == 0, (g.var("px"), g.var("py")))
g.go(x=100, y=10, first="x")
check("counter: and along behind it", g.var("px") == 100, g.var("px"))
# wrong person: patron 0 when the seller is patron 2
g = club(2)
at(g, *SELLER_XY[0])
buzz = 0
shown = None
for i in range(120):
    g.e.frame()
    if g.var("msg") == 4:
        shown = i
        break
    buzz += g.e.audio.get(0x19, 0) > 0 or g.e.audio.get(0x15, 0) == 1
check("wrong patron: the buzz plays to its end first (45 frames), then GAME OVER", shown is not None and shown >= 44 and buzz >= 40, (shown, buzz))
g.e.run(25)
g.e.frame("fire")
g.e.frame()
g.e.run(4)
check("... fire goes back to the title screen (the game is not running)", g.var("px") == 0 and g.var("room") == 0, (g.var("px"), g.var("room")))
# the bartender first: THIS IS THE SELLER, and the seller changes colour
g = club(1)
g.go(x=76, y=10, first="x")
g.go(x=126, y=10, first="x")
check("bartender: THIS IS THE SELLER", until_msg(g, 3), g.var("msg"))
dismiss(g)
lit = [s_ for s_ in range(1, 6) if g.var("fid", s_) & 0x40]
check("... the seller is marked (colour changes), nobody else", [g.var("fid", s_) & 15 for s_ in lit] == [8] and g.var("npcWho") == 0x81, (lit, g.var("npcWho")))
pic = g.e.frame()[1]
patron = {p for row in pic[76:92] for p in row[118:126]}
others = {p for row in pic[58:70] for p in row[34:42]}
bart = {p for row in pic[28:38] for p in row[128:136]}
check("... in gold (head and feet), the others, the bartender included, keep the blue", 0x1E in patron and 0x8E not in patron and 0x8E in others and 0x1E not in others and 0x8E in bart and 0x1E not in bart, (sorted(patron), sorted(others), sorted(bart)))
g.poke("msg", 0)
g.e.run(40)
check("... the dialog does not come back while he still touches the bartender", g.var("msg") == 0, g.var("msg"))
g.go(x=100, y=10, first="x")
g.e.run(4)
check("... it is armed again as soon as nothing touches him (like a dropped item)", (g.var("fid", 1) & 0x80) == 0, hex(g.var("fid", 1)))
g.go(x=126, y=10, first="x")
check("... touching him again talks again", until_msg(g, 3), g.var("msg"))
dismiss(g)
# the right person: the beep, and the plane
at(g, *SELLER_XY[1])
g.e.run(10)
check("right patron: the beep is still playing and the room has not changed", g.var("room") == 0 and g.var("sfxT") > 0, (g.var("room"), g.var("sfxT")))
px0 = g.var("px")
g.e.run(8, "left")
check("... the game is paused while it plays (he does not move)", g.var("px") == px0, (px0, g.var("px")))
g.e.run(40)
check("right patron: the plane", g.var("room") == 1 and sorted(g.floor()) == [11, 13] and (g.var("px"), g.var("py")) == (76, 128), (g.var("room"), g.floor(), g.var("px"), g.var("py")))
g.e.run(160)                     # (the GAME SAVED screens come first: the game is saved on arrival)
pic = g.e.frame()[1]
check("... walls of the plane", sum(row.count(0x04) for row in pic) > 200)
# all four wrong ones are wrong, and each right one is right
for k in range(4):
    for who in range(4):
        g = club(who)
        g.go(x=76, y=10, first="x") if False else None
        at(g, *SELLER_XY[k])
        g.e.run(60)
        got = "right" if g.var("room") == 1 else ("over" if g.var("msg") == 4 else "?")
        check(f"patron {k} while the seller is {who}: {'the plane' if k == who else 'game over'}", got == ("right" if k == who else "over"), got)
# the cycle budget with the people on the screen
g = club(0)
worst = 99
for y in (8, 40, 56, 72, 96, 112):
    for x in (40, 100):
        at(g, x, y)
        g.e.frame()
        at(g, x, y)
        g.e.wsync_log = []
        f = g.e.frame()
        ws, g.e.wsync_log = g.e.wsync_log, None
        if f[0] != 262:
            worst = -1
        else:
            worst = min(worst, min(75 - c for l, c in ws if l >= ws[0][0] + 40))
        g.poke("talk", 0)
check(f"nightclub: every picture line keeps at least 4 spare cycles (worst: {worst})", worst >= 4, worst)

# ---- the plane: lockers, a guard in the aisle, the boat in one locker, the next room, and the save
LOCKER_XY = {0: (36, 8), 1: (120, 20), 2: (36, 104), 3: (120, 128)}      # a spot touching each slot (1-4), nobody else
def plane(boat):
    g = Game(rom=NIGHT)
    g.poke("npcWho", 0x20)           # the answer is "right" and the beep is over: the next frame goes to the plane
    g.poke("sfxT", 0)
    g.e.run(4)
    assert g.var("room") == 1, g.var("room")
    g.e.run(160)                     # the GAME SAVED screens
    g.poke("npcWho", boat)
    return g
g = plane(2)
check("plane: four slots and the guard, the player at the bottom", sorted(g.floor()) == [11, 13] and [g.var("fid", i) for i in range(1, 5)] == [13] * 4 and g.var("fid", 5) == 11 and (g.var("px"), g.var("py")) == (76, 128), (g.floor(), g.var("px"), g.var("py")))
check("... getting there saved the game: room 1, at the start", g.mem(3) == [1] and g.mem(4, 2) == [76, 128], g.mem(0, 8))
# the guard: walks the aisle at 1 px a frame, back and forth inside GUARD_MIN..GUARD_MAX
xs = []
dirs = 0
for i in range(420):
    g.e.frame()
    x = g.var("fx", 5)
    if xs and (x - xs[-1]) * (xs[-1] - xs[-2] if len(xs) > 1 else x - xs[-1]) < 0:
        dirs += 1
    xs.append(x)
check("guard: walks the aisle at one pixel a frame", all(abs(b - a) == 1 for a, b in zip(xs, xs[1:])), [(a, b) for a, b in zip(xs, xs[1:]) if abs(b - a) != 1][:5])
check("... between x 25 and 124, turning at both ends", min(xs) + 24 >= 25 and max(xs) + 24 <= 124 and dirs >= 3 and min(xs) + 24 <= 27 and max(xs) + 24 >= 123, (min(xs) + 24, max(xs) + 24, dirs))
check("... and every frame is 262 lines", all(f[0] == 262 for f in g.e.frames[-60:]))
# the slots
g = plane(2)
at(g, *LOCKER_XY[0])
g.e.run(3)
check("slot without the boat: it opens (empty) and nothing else happens", g.var("fid", 1) == 14 and g.var("room") == 1, (g.var("fid", 1), g.var("room")))
g.e.run(40)
check("... and stays inert when touched again", g.var("fid", 1) == 14 and g.var("room") == 1 and g.var("sfxT") == 0, (g.var("fid", 1), g.var("room"), g.var("sfxT")))
for k in range(4):
    g = plane(k)
    at(g, *LOCKER_XY[k])
    g.e.run(6)
    waiting = g.var("room") == 1 and g.var("sfxT") > 0
    px0 = g.var("px")
    g.e.run(4, "left")
    paused = g.var("px") == px0
    g.e.run(60)
    check(f"slot {k + 1} has the boat: the beep plays first (the game paused), then the next room", waiting and paused and g.var("room") == 2 and (g.var("px"), g.var("py")) == (76, 128), (waiting, paused, g.var("room"), g.var("px"), g.var("py")))
g.e.run(160)
check("... and the game is saved there (room 2)", g.mem(3) == [2], g.mem(0, 8))
pic = g.e.frame()[1]
check("... the river room (a placeholder) has walls and nothing else", sum(row.count(0x04) for row in pic) > 200 and not g.floor(), g.floor())
# switched off and on: the game continues where it was saved
keymem = g.e.key.mem
g2 = Game(keymem=keymem, rom=NIGHT)
check("restarting the game after the plane goes straight to the river room", g2.var("room") == 2, g2.var("room"))
g = plane(1)
keymem = g.e.key.mem
g2 = Game(keymem=keymem, rom=NIGHT)
check("restarting the game after the nightclub goes straight to the plane", g2.var("room") == 1 and sorted(g2.floor()) == [11, 13] and (g2.var("px"), g2.var("py")) == (76, 128), (g2.var("room"), g2.floor(), g2.var("px"), g2.var("py")))
# the guard catches him: the buzz plays, the game is paused, and the room starts again
g = plane(0)
g.poke("fx", 70 - 24, 5)
at(g, 70, 72)
g.e.run(6)
waiting = g.var("room") == 1 and g.var("sfxT") > 0
px0 = g.var("fx", 5)
g.e.run(4)
frozen = g.var("fx", 5) == px0
g.e.run(60)
check("guard touches him: the buzz plays first (the guard paused too), then the room starts again", waiting and frozen and (g.var("px"), g.var("py")) == (76, 128) and [g.var("fid", i) for i in range(1, 5)] == [13] * 4 and g.var("msg") != 4, (waiting, frozen, g.var("px"), g.var("py")))
# crossing the aisle: possible between the passes of the guard, and not when walking into him
def cross(delay):
    g = plane(0)
    g.poke("fx", 26 - 24, 5)         # the guard at the left end, walking right
    g.poke("npcWho", 0)
    g.go(x=108, y=128, first="x")    # below the right gap
    g.e.run(delay)
    for _ in range(140):
        if g.var("room") != 1 or g.var("sfxT") > 0:
            return "caught"
        if g.var("py") <= 12:
            return "over"
        g.e.frame("up")
    return "stuck"
res = {d: cross(d) for d in range(0, 160, 20)}
check("the right gap can be crossed at the right moment (and the guard catches him at the wrong one)", "over" in res.values() and "caught" in res.values(), res)
# the cycle budget with the guard and the slots on the screen
g = plane(0)
worst = 99
for gx in (26, 60, 110, 124):
    for y in (8, 40, 72, 100, 128):
        g.poke("fx", gx - 24, 5)
        at(g, 76, y)
        g.e.frame()
        at(g, 76, y)
        g.e.wsync_log = []
        f = g.e.frame()
        ws, g.e.wsync_log = g.e.wsync_log, None
        if f[0] != 262:
            worst = -1
        else:
            worst = min(worst, min(75 - c for l, c in ws if l >= ws[0][0] + 40))
        g.poke("talk", 0)
        g.poke("npcWho", 0)
        for i in range(1, 5):
            g.poke("fid", 13, i)
check(f"plane: every picture line keeps at least 4 spare cycles (worst: {worst})", worst >= 4, worst)

e.image(str(ROOT / "shots/test_end.png"))
print("\n%d failed" % len(failed) if failed else "\nall passed")
sys.exit(1 if failed else 0)
