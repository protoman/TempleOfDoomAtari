ROM = bin/temple.bin
PY = .venv/bin/python
SRC = $(wildcard src/*.asm src/*.inc)

all: $(ROM)

gen/stamp: tools/gen.py art/room.txt art/sprites.txt art/texts.txt
	$(PY) tools/gen.py art gen
	@touch $@

$(ROM): $(SRC) gen/stamp
	@mkdir -p bin
	cd src && dasm main.asm -f3 -o../$(ROM) -l../bin/temple.lst -s../bin/temple.sym
	@test `stat -c %s $(ROM)` -eq 32768 || { echo "ROM is not 32K"; exit 1; }

run: $(ROM)
	stella -bs F4 $(ROM)

test: $(ROM)
	$(PY) tools/crossbank.py
	$(PY) tools/test.py

clean:
	rm -rf gen bin
