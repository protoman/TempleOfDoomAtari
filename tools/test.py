#!/usr/bin/env python3
"""Headless behaviour tests: make test"""
import sys
from emu import Emu

failed = []


def check(name, ok, info=""):
    print(("ok    " if ok else "FAIL  ") + name + (f"  [{info}]" if info else ""))
    if not ok:
        failed.append(name)


e = Emu()


def var(name, i=0):
    return e.ram[e.sym[name] - 0x80 + i]


def inv():
    return [var("inv", i) for i in range(var("nInv"))]


def go(x=None, y=None, first="x", limit=400):
    """Walk to pixel x / y (px, py), horizontal or vertical first."""
    def step(axis):
        for _ in range(limit):
            if axis == "x" and x is not None:
                cur, tgt, a, b = var("px"), x, "left", "right"
            elif axis == "y" and y is not None:
                cur, tgt, a, b = var("py"), y, "up", "down"
            else:
                return
            if cur == tgt:
                return
            e.frame(a if cur > tgt else b)
    for axis in ("x", "y") if first == "x" else ("y", "x"):
        step(axis)
    e.frame()


def tap(*extra):
    e.frame("fire", *extra)
    e.frame()


e.run(6)
lines = [f[0] for f in e.frames[-3:]]
check("262 lines per frame", lines == [262, 262, 262], lines)
check("192 picture lines", len(e.frames[-1][1]) == 192)
check("starts with an empty inventory", var("nInv") == 0)

# ---- walls
e0 = var("px")
for _ in range(120):
    e.frame("left")
check("stops at the left wall", 8 <= var("px") < e0, var("px"))
go(x=76)
for _ in range(100):
    e.frame("down")
check("stops at the bottom wall", var("py") == 152 - 24, var("py"))
go(x=76, y=128)
for _ in range(200):
    e.frame("up")
check("closed gate blocks the way up", var("py") == 24, var("py"))
go(y=128)

# ---- the arm shows only while walking
def frame_is(label):
    return var("pptr") | var("pptr", 1) << 8 == (e.sym[label] - var("py")) & 0xFFFF


e.frame()
check("stands without the arm", var("moving") == 0 and frame_is("PlayerGfx3"))
e.frame("left")                    # sideways: py must not change between picking the frame and checking it
e.frame("left")                    # the frame is picked in vblank, from the last frame's step
check("walking uses a walk frame", var("moving") > 0 and (frame_is("PlayerGfx") or frame_is("PlayerGfx2")))
seen = set()
for _ in range(20):
    e.frame("left")
    seen.add(frame_is("PlayerGfx"))
check("the walk swings between two frames", seen == {True, False}, seen)
go(x=76, y=128)

# ---- pick the four items up
go(x=100, y=100, first="x")
check("picks up the key", inv() == [1], inv())
go(x=32, y=100, first="x")
go(y=76)
check("picks up the whip", inv() == [1, 2], inv())
go(y=100)
go(x=120)
go(y=36)
check("picks up the torch", inv() == [1, 2, 3], inv())
go(y=24)                           # under the gate, then up beside it
go(x=60)
go(y=12)
check("picks up the gem", inv() == [1, 2, 3, 4], inv())
check("picked ones leave the floor", [var("itemSt", i) for i in range(1, 5)] == [1, 1, 1, 1])

# ---- the button works on release
check("selection starts at slot 0", var("sel") == 0)
e.frame("fire")
check("fire down uses nothing yet", var("torch") == 0 and var("flash") == 0 and var("gate") == 0)
e.frame("fire", "right")
check("hold + right changes the item", var("sel") == 1, var("sel"))
e.frame("fire")
e.frame("fire", "right")
check("hold + right again", var("sel") == 2)
x0 = var("px")
e.frame("fire", "left")
e.frame("fire", "left")
check("does not walk while holding fire", var("px") == x0, f"{x0} -> {var('px')}")
e.frame()
e.frame()
check("release after changing does nothing", var("torch") == 0 and var("flash") == 0 and var("gate") == 0)
check("selection kept", var("sel") == 1 or var("sel") == 2, var("sel"))

# select the torch (slot 2) and tap: it is used on release
while var("sel") != 2:
    e.frame("fire", "right")
    e.frame("fire")
    e.frame()
    e.frame()
t0 = var("torch")
e.frame("fire")
check("torch not used while the button is down", var("torch") == t0)
x0 = var("px")
e.frame("left")                    # the release frame also walks, as the stick is held
check("torch used on release", var("torch") == 1 - t0, var("torch"))

# ---- the key opens the gate
while var("sel") != 0:
    e.frame("fire", "left")
    e.frame("fire")
    e.frame()
    e.frame()
go(x=80, y=24, first="y")
pf2 = var("rowPF2", 0)
tap()
check("key opens the gate", var("gate") == 1 and var("rowPF2", 0) != pf2, f"gate={var('gate')} pf2 {pf2:02x}->{var('rowPF2', 0):02x}")
check("key is used up", inv() == [2, 3, 4], inv())
check("selection stays in range", var("sel") < var("nInv"), var("sel"))

# ---- drop: hold + down
n = var("nInv")
x0 = var("px")
go(x=60, y=24, first="x")
e.frame("fire")
e.frame("fire", "down")
e.frame()
check("hold + down drops the selected item", var("nInv") == n - 1, inv())
dropped = [i for i in (2, 3, 4) if i not in inv()]
check("a drop leaves it on the floor", len(dropped) == 1 and var("itemSt", dropped[0]) == 2)
e.run(5)
check("does not pick it straight back up", var("nInv") == n - 1)
go(x=100, y=24)
go(x=60, y=24)
check("picks it up again after stepping away", var("nInv") == n, inv())

# ---- out through the gate
go(x=76, y=40, first="x")
go(y=0)
check("walks out through the open gate", var("won") == 1, f"py={var('py')}")

# ---- RESET restarts
e.held = {"reset"}
e.run(3, "reset")
e.run(5)
check("RESET restarts", var("nInv") == 0 and var("won") == 0 and var("gate") == 0)

e.image(str(__import__("pathlib").Path(__file__).resolve().parent.parent / "shots/test_end.png"))
print("\n%d failed" % len(failed) if failed else "\nall passed")
sys.exit(1 if failed else 0)
