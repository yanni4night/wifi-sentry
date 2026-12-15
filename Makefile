APP_NAME := WiFiSentry
BUILD_DIR := build
DIST_DIR := dist
APP_BUNDLE := $(DIST_DIR)/$(APP_NAME).app
CONTENTS_DIR := $(APP_BUNDLE)/Contents
MACOS_DIR := $(CONTENTS_DIR)/MacOS
RESOURCES_DIR := $(CONTENTS_DIR)/Resources
BINARY := $(MACOS_DIR)/$(APP_NAME)
ICON_SOURCE := resources/AppIcon-1024.png
APP_ICON := resources/AppIcon.icns
ICONSET_DIR := $(BUILD_DIR)/AppIcon.iconset

CC := clang
CFLAGS := -fobjc-arc -Wall -Wextra -Wno-unused-parameter -mmacosx-version-min=13.0
ARCHS ?= x86_64 arm64
ARCH_FLAGS := $(foreach arch,$(ARCHS),-arch $(arch))
FRAMEWORKS := -framework Foundation -framework AppKit -framework CoreWLAN -framework ServiceManagement

APP_SOURCES := $(wildcard src/*.m)

TEST_SOURCES := $(wildcard tests/*.m) src/CWDecision.m src/CWConfigStore.m src/CWWiFiMonitor.m src/CWLoginItemManager.m

SCREENSHOT_SOURCES := tools/screenshots.m src/CWDecision.m src/CWToneStyle.m \
                      src/CWBannerView.m src/CWCardView.m src/CWBorderView.m \
                      src/CWConfigStore.m src/CWLoginItemManager.m \
                      src/CWMessageEditorView.m src/CWSettingsWindowController.m

.PHONY: all build run install clean test screenshots icon

all: build

build: $(BINARY)

$(BINARY): $(APP_SOURCES) $(wildcard src/*.h) Info.plist $(APP_ICON)
	@mkdir -p "$(MACOS_DIR)" "$(RESOURCES_DIR)"
	$(CC) $(CFLAGS) $(ARCH_FLAGS) $(APP_SOURCES) $(FRAMEWORKS) -o "$(BINARY)"
	@cp Info.plist "$(CONTENTS_DIR)/Info.plist"
	@cp "$(APP_ICON)" "$(RESOURCES_DIR)/AppIcon.icns"
	@codesign --force --sign - "$(APP_BUNDLE)"

icon: $(APP_ICON)

$(APP_ICON): $(ICON_SOURCE)
	@mkdir -p "$(ICONSET_DIR)"
	@sips -z 16 16 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_16x16.png" >/dev/null
	@sips -z 32 32 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_16x16@2x.png" >/dev/null
	@sips -z 32 32 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_32x32.png" >/dev/null
	@sips -z 64 64 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_32x32@2x.png" >/dev/null
	@sips -z 128 128 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_128x128.png" >/dev/null
	@sips -z 256 256 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_128x128@2x.png" >/dev/null
	@sips -z 256 256 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_256x256.png" >/dev/null
	@sips -z 512 512 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_256x256@2x.png" >/dev/null
	@sips -z 512 512 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_512x512.png" >/dev/null
	@sips -z 1024 1024 "$(ICON_SOURCE)" --out "$(ICONSET_DIR)/icon_512x512@2x.png" >/dev/null
	@iconutil -c icns "$(ICONSET_DIR)" -o "$(APP_ICON)"

run: build
	open "$(APP_BUNDLE)"

install: build
	rm -rf "/Applications/$(APP_NAME).app"
	cp -R "$(APP_BUNDLE)" "/Applications/"
	open "/Applications/$(APP_NAME).app"

$(BUILD_DIR)/tests: $(TEST_SOURCES) $(wildcard tests/*.h) $(wildcard src/*.h)
	@mkdir -p "$(BUILD_DIR)"
	$(CC) $(CFLAGS) -Isrc $(TEST_SOURCES) $(FRAMEWORKS) -o "$@"

test: $(BUILD_DIR)/tests
	"$(BUILD_DIR)/tests"

screenshots:
	@mkdir -p "$(BUILD_DIR)" docs/images
	$(CC) $(CFLAGS) -Isrc $(SCREENSHOT_SOURCES) $(FRAMEWORKS) -o "$(BUILD_DIR)/screenshots"
	"$(BUILD_DIR)/screenshots"

clean:
	rm -rf "$(BUILD_DIR)" "$(DIST_DIR)"
