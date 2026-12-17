; Zero page: the 128 bytes of RIOT RAM. The stack grows down from $FF.
    seg.u ram
    org $80

; ---- kernel. The first 14 bytes are also the six text pointers (tPtr) and, with the next
; few, the SaveKey scratch: none of it is needed outside the picture and the vblank.
pptr        ds 2        ; player graphics, already offset by -py so Y = screen line indexes it
iptr        ds 2        ; floor item graphics of the current row, offset by -row*8
nIptr       ds 2        ; the same for the next row, copied in on the last line of a row
icon        ds MAX_INV*2 ; pointers to the HUD icons (lo, hi); hi is set again every frame
curX        ds 1        ; x of the item in this row, 0 = none (already minus BIAS, see kernel.asm)
nCurX       ds 1
nId         ds 1        ; item id of the next row's object (its colour), copied to curId on the last line of a row
curId       ds 1
row         ds 1        ; room row 0..19 being drawn
row8        ds 1        ; row * 8
hrow        = row       ; HUD glyph line: the room's rows are done by then
tmp         ds 1
tmp2        ds 1
mptr        = tmp       ; the shot's pattern pointer (tmp, tmp2): set last in the vblank, used by the room lines only
rowItem     ds 21       ; per room row: floor slot drawn there, 0 = none (+1 spare)
rowD        ds 1        ; the dictionary row of the row being drawn (and, from line 3 on, of the next one: see RoomRows)
rowPtr      ds 2        ; the room's list of 20 dictionary rows, indexed by `row`

; ---- game
frame       ds 1
px          ds 1        ; left edge of the player in pixels
py          ds 1        ; top line, 0..152-PH
moving      ds 1        ; non-zero: the player stepped this frame (else the stand frame)
opx         ds 1        ; the last position the TIA found free (CXP0FB), where a wall hit puts him back
opy         ds 1
probe       ds 1        ; 0, or after a diagonal hit: 1 = trying only the horizontal part, 2 = only the vertical
blocked     ds 1        ; directions that hit a wall, not tried again until released (or every 16th frame)
face        ds 1        ; bit 0 the flute is playing, 1 the second half of its tune,
                        ; 3 facing left (it is the REFP0 value), 4-7 the way he last moved
buttons     ds 1        ; held, see BTN_*
prev        ds 1        ; held last frame
pressed     ds 1        ; went down this frame
cancel      ds 1        ; non-zero: this hold of the button did something else, no use on release
sel         ds 1        ; selected inventory slot
nInv        ds 1
inv         ds MAX_INV  ; carried items, 0 = empty. Bits 0-3 id, 4-6 uses left (7 = no limit)
room        ds 1
; floor objects of the room you are in, slots 1-7 (slot 0 is never used: it reads as "no item")
fid         ds 10       ; as inv, bit 7: just dropped, not pickable until you step off it. 0 = free. Slots 8-9: the lower halves
fx          ds 10       ; screen x minus BIAS, so that 0 can mean "no item".   of people (BuildRows fills them)
fr0         ds 7        ; room row, slots 1-7
fr          = fr0-1     ; (slot 0 has none: it never draws)
gate        ds 1
seed        ds 1        ; the forest: decides which bushes hide the stones. 0 = not decided yet
stones      ds 1        ; bits 0-4: which of the five have been found, bits 5-7: how many are in the door's slots
prog        ds 1        ; how far the game has got, see PR_* in main.asm. All that is kept of a zone once it is done
noKey       ds 1        ; 1: no SaveKey in the right port. Passwords instead of saves, items load from the ROM
talk        ds 1        ; the id of the person he just touched, until the frame boundary handles it (Overscan)
mk          ds 5        ; the plane: its 4 slot rows, index 1-4 (0 stays 0 = no marker). Bit 1 = left marker closed, bit 2 = right
gst         ds 1        ; the plane: the guard's move. Bits 0-3 frames left, bits 4-5 direction (right, left, up, down)
hp          = gst       ; the forest: bits 6-7 hits taken, bits 0-5 how much longer he can't be hit again (2 frames each)
snakeY      = mk+3      ; the forest: the snake's line, 0-159; from 160 up it is waiting to come in
snakeX      = mk+4      ; and its x, 0 = none picked yet
snakePose   = mk+2      ; and which of its 7 animation frames is showing
flash       = mk+3      ; the temple's rooms: a timer (in the gallery: of the camera's flash),
temple      = mk+4      ; bit 0 the room has been set up, bit 1 he was touching a bell last frame,
film        = stones    ; the gallery's film, a bit per shot, and
bells       = stones    ; the bell room: bits 0-2 the note, bits 3-4 the round, bit 7 the room is playing
ghostT      = mk+3      ; the cemetery: frames left of the ghost's blinking
tombs       = mk+4      ; and which tombs have been checked
mazeSeq     = mk+1      ; the maze: the four ways out, 2 bits each, first one lowest (0 up, 1 down, 2 left, 3 right)
talked      = mk+2      ; the village: who he has talked to since he came in, bit k-1 = slot k
mazeStep    = mk+2      ; and how many of them have been taken
npcWho      ds 1        ; the nightclub: which patron (0-3) is the right one; bit 7 = the bartender has pointed him out
shx         ds 1        ; the shot (missile 0): x of its left edge
shy         ds 1        ; its top line (it is 2 lines tall), 0..159
shd         ds 1        ; direction bits (BTN_*), bit 0 = boomerang, bit 1 = on its way back
shn         ds 1        ; 0 = no shot, else the steps it has left
sfxT        ds 1
msg         ds 1        ; the message on screen while a message is up (the I2C code uses tmp/tmp2 meanwhile)
iter        ds 1
dropR       ds 1
saveStep    ds 1        ; 0 = nothing to save, else the next step of a checkpoint save (1-4 items, 5 inventory, 6 header)
ulX         = dropR     ; HUD cursor (the ball) x under the selected slot, 0 = none. Set by HudPrep, read by the kernel:
ulCol       = iter      ; both are scratch everywhere else
grace       ds 1        ; frames after boot during which RESET is ignored (Stella presses it at launch)

    echo "RAM used:", (. - $80)d, "bytes, stack room:", ($100 - .)d
