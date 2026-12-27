PLUGIN := io.github.asikeida.wallshiftadvanced
VERSION := $(shell awk -F'"' '/"Version"/ { print $$4; exit }' $(PLUGIN)/metadata.json)
ARCHIVE := wallshift-advanced-$(VERSION).tar.gz
SOURCE_DATE_EPOCH ?= $(shell git log -1 --format=%ct 2>/dev/null || date +%s)
QSB ?= $(shell command -v qsb 2>/dev/null || command -v qsb6 2>/dev/null || printf '%s' /usr/lib/qt6/bin/qsb)
QSB_FLAGS := --qsbversion 64 --glsl "150,300 es,310 es"
QMLLINT ?= $(shell command -v qmllint6 2>/dev/null || test ! -x /usr/lib/qt6/bin/qmllint || printf '%s' /usr/lib/qt6/bin/qmllint)
QMLLINT := $(if $(QMLLINT),$(QMLLINT),qmllint)
QMLLINT_FLAGS := --unqualified disable --missing-property disable --unused-imports disable
SHADER_DIR := $(PLUGIN)/contents/ui/shaders
HELPER := tools/wallshift-next
KWIN_SCRIPT_ID := io.github.asikeida.wallshiftadvanced.next
KWIN_SCRIPT := tools/kwin-script/$(KWIN_SCRIPT_ID)
SYSTEMD_UNIT := tools/systemd/wallshift-next.service
USER_BIN ?= $(HOME)/.local/bin
USER_SYSTEMD ?= $(HOME)/.config/systemd/user
SHADERS := crossfade simple wipe wave grow outer stripes pixelate iris portal advanced
PO := po/zh_CN/io.github.asikeida.wallshiftadvanced.po
MO := $(PLUGIN)/contents/locale/zh_CN/LC_MESSAGES/plasma_wallpaper_io.github.asikeida.wallshiftadvanced.mo

.PHONY: integration test all shaders translations check dist release-check install upgrade clean

all: shaders translations

shaders:
	@for f in $(SHADERS); do \
		echo "Compiling $$f..."; \
		$(QSB) $(QSB_FLAGS) $(SHADER_DIR)/$$f.frag -o $(SHADER_DIR)/$$f.frag.qsb || exit 1; \
	done

translations:
	msgfmt --check --check-format -o $(MO) $(PO)

integration: test
	QT_NO_XDG_DESKTOP_PORTAL=1 dbus-run-session -- python tests/runtime.py
	timeout 25 sh tests/media.sh

test:
	QT_QPA_PLATFORM=offscreen /usr/lib/qt6/bin/qmltestrunner -input tests/tst_playlist.qml
	sh tests/control.sh

check: all test
	$(QMLLINT) $(QMLLINT_FLAGS) $(PLUGIN)/contents/ui/*.qml
	sh -n $(HELPER)
	systemd-analyze --user verify $(SYSTEMD_UNIT)
	@test "$$(find $(PLUGIN) -type f -name metadata.json | wc -l)" -eq 1 || { \
		echo "Wallpaper package must contain exactly one metadata.json" >&2; \
		exit 1; \
	}

dist: check
	@tar --sort=name --mtime="@$(SOURCE_DATE_EPOCH)" --owner=0 --group=0 --numeric-owner \
		-C $(PLUGIN) -cf - metadata.json contents | gzip -n > $(ARCHIVE)
	@test "$$(tar -tzf $(ARCHIVE) | grep -Ec '(^|/)metadata\.json$$')" -eq 1 || { \
		echo "Archive must contain exactly one metadata.json" >&2; \
		exit 1; \
	}
	@echo "Created $(ARCHIVE)"

release-check: dist
	@command -v appstreamcli >/dev/null || { echo "appstreamcli is required" >&2; exit 1; }
	@tmp="$$(mktemp)"; trap 'rm -f "$$tmp"' EXIT; \
		kpackagetool6 --type Plasma/Wallpaper --appstream-metainfo $(PLUGIN) > "$$tmp"; \
		appstreamcli validate --pedantic "$$tmp"

install:
	kpackagetool6 --type Plasma/Wallpaper --install $(PLUGIN)
	install -Dm755 tools/wallshift $(USER_BIN)/wallshift
	install -Dm755 $(HELPER) $(USER_BIN)/wallshift-next
	install -Dm644 $(SYSTEMD_UNIT) $(USER_SYSTEMD)/wallshift-next.service
	kpackagetool6 --type KWin/Script --install $(KWIN_SCRIPT)
	kwriteconfig6 --file kwinrc --group Plugins --key $(KWIN_SCRIPT_ID)Enabled true
	systemctl --user daemon-reload
	qdbus6 org.kde.KWin /KWin reconfigure

upgrade:
	kpackagetool6 --type Plasma/Wallpaper --upgrade $(PLUGIN)
	install -Dm755 tools/wallshift $(USER_BIN)/wallshift
	install -Dm755 $(HELPER) $(USER_BIN)/wallshift-next
	install -Dm644 $(SYSTEMD_UNIT) $(USER_SYSTEMD)/wallshift-next.service
	@if ! kpackagetool6 --type KWin/Script --upgrade $(KWIN_SCRIPT); then \
		kpackagetool6 --type KWin/Script --install $(KWIN_SCRIPT); \
	fi
	kwriteconfig6 --file kwinrc --group Plugins --key $(KWIN_SCRIPT_ID)Enabled true
	systemctl --user daemon-reload
	qdbus6 org.kde.KWin /KWin reconfigure

clean:
	rm -f $(SHADER_DIR)/*.qsb $(ARCHIVE)
