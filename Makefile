# blood-oracle build. Requires the Blood compiler (tested with blood 0.0.22).
BLOOD ?= blood
PREFIX ?= $(HOME)/.local
BIN := blood-oracle

.PHONY: all build release test self-test install clean

all: release

build:
	$(BLOOD) build -o $(BIN)

release:
	$(BLOOD) build --release -o $(BIN)

test:
	$(BLOOD) test

self-test: release
	./$(BIN) self-test
	sh scripts/self-test.sh ./$(BIN)

install: release
	install -d $(PREFIX)/bin
	install -m 755 $(BIN) $(PREFIX)/bin/$(BIN)

clean:
	rm -f $(BIN)
	rm -rf .blood
