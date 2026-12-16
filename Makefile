ROM = bin/temple.bin
PLANE = bin/temple_test.bin
PY = .venv/bin/python
SRC = $(wildcard src/*.asm src/*.inc)

all: $(ROM)

gen/stamp: tools/gen.py art/rooms.txt art/sprites.txt art/texts.txt art/dialogs.txt art/river.txt
	$(PY) tools/gen.py art gen
	@touch $@

# START_ROOM: 0 the nightclub (the game), 1 the plane (the build the older tests walk around in)
$(ROM): $(SRC) gen/stamp
	@mkdir -p bin
	cd src && dasm main.asm -f3 -DSTART_ROOM=0 -o../$(ROM) -l../bin/temple.lst -s../bin/temple.sym
	@test `stat -c %s $(ROM)` -eq 32768 || { echo "ROM is not 32K"; exit 1; }

$(PLANE): $(SRC) gen/stamp
	cd src && dasm main.asm -f3 -DSTART_ROOM=13 -o../$(PLANE) -l../bin/temple_test.lst -s../bin/temple_test.sym

run: $(ROM)
	stella -bs F4 $(ROM)

test: $(ROM) $(PLANE)
	$(PY) tools/crossbank.py
	$(PY) tools/test.py

clean:
	rm -rf gen bin
