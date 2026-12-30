# SPDX-License-Identifier: MIT

CC ?= gcc
PKG_CONFIG ?= pkg-config
WAYLAND_SCANNER ?= wayland-scanner

PREFIX ?= /usr
BINDIR ?= $(PREFIX)/bin
SYSCONFDIR ?= /etc
DATADIR ?= $(PREFIX)/share
DOCDIR ?= $(DATADIR)/doc/phantom-display
DESTDIR ?=

CFLAGS ?= -O2
override CFLAGS += -Wall -Wextra
CPPFLAGS += $(shell $(PKG_CONFIG) --cflags wayland-client)
LDLIBS += $(shell $(PKG_CONFIG) --libs wayland-client)

PROTO = zkde-screencast-unstable-v1
PROTO_XML = $(PROTO).xml
PROTO_HEADER = $(PROTO)-client-protocol.h
PROTO_SOURCE = $(PROTO)-protocol.c

.PHONY: all check install clean

all: phantom-display-headless

$(PROTO_HEADER): $(PROTO_XML)
	$(WAYLAND_SCANNER) client-header $< $@

$(PROTO_SOURCE): $(PROTO_XML)
	$(WAYLAND_SCANNER) private-code $< $@

phantom-display-headless: phantom-display.c $(PROTO_HEADER) $(PROTO_SOURCE)
	$(CC) $(CPPFLAGS) $(CFLAGS) $(LDFLAGS) \
		-o $@ phantom-display.c $(PROTO_SOURCE) $(LDLIBS)

check: phantom-display-headless
	bash -n phantom-display
	./phantom-display-headless --help >/dev/null

install: phantom-display-headless
	install -Dm755 phantom-display-headless \
		$(DESTDIR)$(BINDIR)/phantom-display-headless
	install -Dm755 phantom-display \
		$(DESTDIR)$(BINDIR)/phantom-display
	@if [ -e "$(DESTDIR)$(SYSCONFDIR)/phantom-display.conf" ]; then \
		echo "keeping existing $(DESTDIR)$(SYSCONFDIR)/phantom-display.conf"; \
	else \
		install -Dm644 phantom-display.conf \
			"$(DESTDIR)$(SYSCONFDIR)/phantom-display.conf"; \
	fi
	install -Dm644 phantom-display.kwin.desktop \
		$(DESTDIR)$(DATADIR)/applications/phantom-display.kwin.desktop
	install -Dm644 $(PROTO_XML) \
		$(DESTDIR)$(DATADIR)/phantom-display/$(PROTO_XML)
	install -Dm644 sunshine-wayland.override.conf \
		$(DESTDIR)$(DOCDIR)/sunshine-wayland.override.conf
	install -Dm644 README.md \
		$(DESTDIR)$(DOCDIR)/README.md
	install -Dm644 LICENSE \
		$(DESTDIR)$(DATADIR)/licenses/phantom-display/LICENSE

clean:
	rm -f phantom-display-headless $(PROTO_HEADER) $(PROTO_SOURCE)
