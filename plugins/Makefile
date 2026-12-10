# ==============================================================================
# Serpantinum (Modified by Eng: Zeyad Shehata) — Native C++ Hyprland Plugins
# Compiles libhypr-minimize.so & libhypr-snapzones.so against local Hyprland ABI
# ==============================================================================

CXX       ?= g++
PREFIX    ?= $(HOME)/.local
LIBDIR    ?= $(PREFIX)/lib/hyprland

HYPR_CFLAGS := $(shell pkg-config --cflags hyprland 2>/dev/null)
XCB_CFLAGS  := $(shell pkg-config --cflags xcb xcb-icccm 2>/dev/null)

CXXFLAGS  ?= -std=c++23 -O2 -Wall -Wextra -Wno-unused-parameter -fPIC -shared
CPPFLAGS  += -DWLR_USE_UNSTABLE $(HYPR_CFLAGS) $(XCB_CFLAGS)

TARGETS   := build/libhypr-minimize.so build/libhypr-snapzones.so

.PHONY: all check-deps install clean

all: check-deps $(TARGETS)

check-deps:
	@command -v $(CXX) >/dev/null 2>&1 || { echo "Error: $(CXX) not found. Install g++ / build-essential."; exit 1; }
	@pkg-config --exists hyprland || { \
		echo "Error: Hyprland development headers (hyprland.pc) not found."; \
		echo "  Ubuntu/Debian: sudo apt install hyprland-dev build-essential pkg-config"; \
		echo "  Arch Linux:    sudo pacman -S hyprland base-devel"; \
		echo "  Fedora:        sudo dnf install hyprland-devel gcc-c++ pkgconf"; \
		exit 1; \
	}

build:
	@mkdir -p build

build/libhypr-minimize.so: hypr-minimize/main.cpp | build
	@echo "==> Compiling libhypr-minimize.so (Hyprland $$(pkg-config --modversion hyprland))..."
	$(CXX) $(CXXFLAGS) $(CPPFLAGS) $< -o $@

build/libhypr-snapzones.so: hypr-snapzones/main.cpp | build
	@echo "==> Compiling libhypr-snapzones.so (Hyprland $$(pkg-config --modversion hyprland))..."
	$(CXX) $(CXXFLAGS) $(CPPFLAGS) $< -o $@

install: all
	@mkdir -p "$(LIBDIR)"
	install -m 755 build/libhypr-minimize.so "$(LIBDIR)/libhypr-minimize.so"
	install -m 755 build/libhypr-snapzones.so "$(LIBDIR)/libhypr-snapzones.so"
	@echo "✓ Installed plugins to $(LIBDIR)"

clean:
	rm -rf build
