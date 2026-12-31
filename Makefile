# Usage: make install && make export
# To use another Godot binary: make export GODOT=/path/to/godot
GODOT ?= godot
OUT   := build/web

TEMPLATES := $(HOME)/Library/Application Support/Godot/export_templates

.PHONY: install build export

# Install Godot and the matching web export templates (macOS, large download).
install:
	@command -v "$(GODOT)" >/dev/null || brew install --cask godot
	@set -e; \
	version=$$("$(GODOT)" --version | sed -nE 's/^([0-9.]+)\.(stable)\..*/\1.\2/p'); \
	test -n "$$version" || { echo "Only stable Godot releases are supported"; exit 1; }; \
	dir="$(TEMPLATES)/$$version"; \
	if test -f "$$dir/web_nothreads_release.zip"; then echo "Templates $$version already installed"; exit 0; fi; \
	tag="$${version%.stable}-stable"; \
	archive="$$(mktemp -d)/templates.tpz"; \
	curl -fL -o "$$archive" "https://github.com/godotengine/godot/releases/download/$$tag/Godot_v$${tag}_export_templates.tpz"; \
	mkdir -p "$$dir"; \
	unzip -ojq "$$archive" 'templates/web_*' templates/version.txt -d "$$dir"; \
	echo "Installed web templates $$version"; \
	echo "Downloaded archive is no longer needed: $$archive"

# Import assets.
build:
	"$(GODOT)" --headless --path . --import

# Export the web version to build/web.
export: build
	mkdir -p $(OUT)
	touch build/.gdignore
	"$(GODOT)" --headless --path . --export-release "Web" $(OUT)/index.html
	@for f in html js wasm pck; do \
		test -s $(OUT)/index.$$f || { echo "Export failed: $(OUT)/index.$$f missing"; exit 1; }; \
	done
	@echo "Done. Test with: python3 -m http.server 8000 --bind 127.0.0.1 --directory $(OUT)"
