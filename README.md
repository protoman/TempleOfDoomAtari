# Temple of Doom 2600

Sequel idea to *Raiders of the Lost Ark* for the Atari 2600: item based puzzles, one controller.
32K ROM, F4 bankswitching (8 banks, only bank 0 used so far), NTSC.

This is the skeleton: one room, a player, four items to pick up and use.

## Controls (one joystick)

| Action               | Input                                                       |
|----------------------|-------------------------------------------------------------|
| Walk                 | stick                                                       |
| Use the selected item| tap the button (it happens on **release**)                  |
| Change item          | hold the button + left / right                              |
| Drop the item        | hold the button + down                                      |
| Restart              | RESET                                                       |

Changing or dropping an item cancels that hold: letting go afterwards does nothing. You do not
walk while the button is held. The cursor (a TIA ball) under the inventory is white when idle, gold while
the button is held (it will use the item on release) and red once the hold was cancelled.

## The room

Walk over an item to take it (four slots). The gate at the top is locked: stand under it and use
the key. The torch lights the room, the whip cracks, the gem does nothing yet. Walk out of the
open gate to finish.

## Build

    make            # bin/temple.bin (needs dasm and python3)
    make run        # stella -bs F4
    make test       # headless tests, needs .venv with py65 and pillow
    tools/snap.sh out.png 8 "ram \$ce \$04"    # picture from real Stella

`.venv`: `python3 -m venv .venv && .venv/bin/pip install py65 pillow`.
Art is ASCII in `art/` (room and sprites), `tools/gen.py` turns it into `gen/*.inc`.

## Layout

    src/main.asm    banks, constants, boot stub in every bank
    src/kernel.asm  display kernel (room, floor items, HUD)
    src/game.asm    boot, frame loop, input, inventory, movement
    src/data.asm    tables
    tools/emu.py    headless 2600 (from Rockbot), tools/test.py tests, tools/shot.py pictures

Kernel and timing notes are in the header comments of `kernel.asm`; general 2600 notes shared
between projects are in `../2600_NOTES.md`.

## SaveKey (required)

The game needs a SaveKey (or AtariVox) in the right port. Without one it shows "SAVEKEY REQUIRED FOR THIS GAME".
Walk onto the checkpoint (the small pillar on the right of the room) to save the room, position, inventory, item
uses and the state of the world. RESET shows the title screen (name, the player with a ring of eight empty item slots, a tune); press fire to go on and continue from the save. Hold SELECT while pressing fire on the title to start over.
Layout and rules: see `src/savekey.asm` and `../2600_NOTES.md`.
