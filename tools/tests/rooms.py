"""Every room keeps a 262 line frame (the river has its own kernel and is not included), and snakes are only
where they belong."""
import collections
from common import check, continue_in, village_key

names = {0: "nightclub", 1: "plane", 3: "maze", 4: "village", 5: "bar", 6: "village temple", 7: "common house",
         8: "mayor", 9: "store", 10: "cemetery", 11: "square", 12: "jungle entrance", 13: "forest, top row 2nd",
         14: "forest, top row 3rd", 15: "forest, top row 4th", 16: "forest, the man", 17: "forest, bottom row 2nd",
         18: "forest, bottom row 3rd", 19: "temple entrance", 20: "dinner room", 22: "bell room", 23: "dark gallery", 24: "ritual room", 25: "dungeon", 26: "library", 27: "hall of idols"}
snake_rooms = {13, 14, 15, 17, 18}
key = village_key()
for room, name in names.items():
    e = continue_in(key, room)
    lens = collections.Counter()
    seen = False
    for _ in range(230 if 12 <= room <= 19 else 60):
        if 12 <= room <= 19:
            e.ram[e.sym["hp"] - 0x80] = 1
        e.frame()
        lens[e.frames[-1][0]] += 1
        if 12 <= room <= 19:
            seen |= any(e.ram[e.sym["fid"] - 0x80 + i] & 0x1e == 30 for i in range(1, 8))
    check(f"{name}: 262 lines", set(lens) == {262}, dict(lens))
    if 12 <= room <= 19:
        check(f"{name}: {'snakes' if room in snake_rooms else 'no snakes'}", seen == (room in snake_rooms))
