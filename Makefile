# Cmd-K build, sign and install. Run on the Mac that will run Cmd-K (the signing identity lives in
# that Mac's login keychain). Everything is signed the same way every time, so the Accessibility
# grant (keyed to the "CmdK Local Signing" certificate) survives rebuilds.
#
#   make cert      once per Mac: create the "CmdK Local Signing" identity (may ask for your password)
#   make install   build, sign, install to ~/Applications and relaunch
#   make update    git pull, then install
#   make test      run the unit tests and the design lint
#   make lint-design  flag UI values that should come from Theme (docs/design.md)
#   make snapshots  render every pane in light and dark mode to build/snapshots (sample menus)
#   make dump      print how every open app flows through the layers (ARGS=--tree for menus)
#   make release-cert  once, on the Mac that releases: create the "CmdK Release Signing" identity
#   make release   build an Apple silicon Cmd-K.app signed with the release cert, publish a GitHub release

APP_NAME    := CmdK
BUNDLE      := Cmd-K
IDENTITY    ?= CmdK Local Signing
INSTALL_DIR ?= $(HOME)/Applications
APP         := build/$(BUNDLE).app
BIN         := .build/release

.PHONY: help test lint-design snapshots build app icon cert sign install update release-cert release dump clean

help:
	@sed -n '1,13p' Makefile | sed 's/^# \{0,1\}//'

test: lint-design
	swift test

lint-design:
	scripts/check-design-test.sh
	scripts/check-design.sh

build:
	swift build -c release --product $(APP_NAME)
	swift build -c release --product cmdk-dump

app: build
	rm -rf $(APP)
	mkdir -p $(APP)/Contents/MacOS
	cp $(BIN)/$(APP_NAME) $(APP)/Contents/MacOS/$(APP_NAME)
	cp Resources/Info.plist $(APP)/Contents/Info.plist
	mkdir -p $(APP)/Contents/Resources
	cp Resources/AppIcon.icns $(APP)/Contents/Resources/AppIcon.icns

# Redraw the app icon (scripts/make-icon.swift) into Resources/AppIcon.icns. Commit the result.
icon:
	rm -rf build/AppIcon.iconset && mkdir -p build/AppIcon.iconset
	swift scripts/make-icon.swift build/icon-1024.png
	for s in 16 32 128 256 512; do \
		sips -z $$s $$s build/icon-1024.png --out build/AppIcon.iconset/icon_$${s}x$${s}.png >/dev/null; \
		d=$$((s * 2)); sips -z $$d $$d build/icon-1024.png --out build/AppIcon.iconset/icon_$${s}x$${s}@2x.png >/dev/null; \
	done
	iconutil -c icns build/AppIcon.iconset -o Resources/AppIcon.icns

cert:
	scripts/make-signing-cert.sh "$(IDENTITY)"

sign: app
	@security find-identity -v -p codesigning | grep -qF '"$(IDENTITY)"' || \
		{ echo "No \"$(IDENTITY)\" signing identity on this Mac. Run: make cert"; exit 1; }
	codesign --force --sign "$(IDENTITY)" $(APP)
	codesign --verify --strict $(APP)
	@codesign -d -r- $(APP) 2>&1 | grep designated

install: sign
	@pkill -x $(APP_NAME) && sleep 1 || true
	mkdir -p $(INSTALL_DIR)
	rm -rf $(INSTALL_DIR)/$(APP_NAME).app $(INSTALL_DIR)/$(BUNDLE).app
	ditto $(APP) $(INSTALL_DIR)/$(BUNDLE).app
	open $(INSTALL_DIR)/$(BUNDLE).app
	@echo "Installed $(INSTALL_DIR)/$(BUNDLE).app"

update:
	git pull --ff-only
	$(MAKE) install

# Version comes from CFBundleShortVersionString in Resources/Info.plist. DRY_RUN=1 skips tag and publish.
release-cert:
	scripts/make-release-cert.sh

release:
	scripts/release.sh

# Offscreen, from a debug build, with sample menus in a throwaway home; -appsFilter all lists them.
snapshots:
	swift build --product $(APP_NAME)
	rm -rf build/snapshots build/snapshot-home && mkdir -p build/snapshot-home
	CFFIXED_USER_HOME=$(CURDIR)/build/snapshot-home CMDK_SNAPSHOT_DIR=$(CURDIR)/build/snapshots \
		.build/debug/$(APP_NAME) -appsFilter all

dump: build
	$(BIN)/cmdk-dump $(ARGS)

clean:
	rm -rf build .build
