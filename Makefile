AS=ca65
LD=ld65

.PHONY: all clean
all: build/minitelc64.prg

build:
	mkdir -p $@

# Generate both font banks together; g0.bin is a source asset.
build/font.bin build/g2.bin &: genfont.py g0.bin | build
	python3 genfont.py

build/main.o: main.s g0.bin build/font.bin build/g2.bin | build
	$(AS) $(ASFLAGS) -o $@ $<

build/minitelc64.prg: build/main.o c64.cfg
	$(LD) -C c64.cfg -o $@ $<

clean:
	rm -rf build
