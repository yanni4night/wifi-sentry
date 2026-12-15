APP_NAME := CorpWiFiWarn
DIST_DIR := dist
APP_BUNDLE := $(DIST_DIR)/$(APP_NAME).app
CONTENTS_DIR := $(APP_BUNDLE)/Contents
MACOS_DIR := $(CONTENTS_DIR)/MacOS
BINARY := $(MACOS_DIR)/$(APP_NAME)

CC := clang
CFLAGS := -fobjc-arc -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=13.0
FRAMEWORKS := -framework Foundation -framework AppKit -framework CoreWLAN -framework ServiceManagement

APP_SOURCES := $(wildcard src/*.m)

.PHONY: all build run install clean

all: build

build: $(BINARY)

$(BINARY): $(APP_SOURCES) Info.plist
	@mkdir -p "$(MACOS_DIR)"
	$(CC) $(CFLAGS) $(APP_SOURCES) $(FRAMEWORKS) -o "$(BINARY)"
	@cp Info.plist "$(CONTENTS_DIR)/Info.plist"
	@codesign --force --sign - "$(APP_BUNDLE)"

run: build
	open "$(APP_BUNDLE)"

install: build
	rm -rf "/Applications/$(APP_NAME).app"
	cp -R "$(APP_BUNDLE)" "/Applications/"
	open "/Applications/$(APP_NAME).app"

clean:
	rm -rf "$(DIST_DIR)"
