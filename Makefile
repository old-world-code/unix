.DEFAULT_GOAL := all

TARGET   ?= c
VERB     ?= boot
QEMU     ?= qemu-system-i386
GDB      ?= gdb
GDB_PORT ?= 1234
PYTHON   ?= python3

PDP7_URL    := https://github.com/dspinellis/unix-history-repo.git
PDP7_COMMIT := d0d404ce50489bf40a96165ff2fa7291194301b1
boot_targets   := c c-qemu x86 pdp7
build_targets  := $(boot_targets)
debug_targets  := $(filter-out pdp7,$(boot_targets))
attach_targets := $(filter-out c,$(debug_targets))

.PHONY: all source build boot debug attach show targets check clean help
all: source build-c build-c-qemu build-x86

source:
	@tools/checkout $(PDP7_URL) $(PDP7_COMMIT) pdp7

build: build-$(TARGET)
boot: boot-$(TARGET)
debug: debug-$(TARGET)
attach: attach-$(TARGET)

targets:
	@printf '%s\n' $($(VERB)_targets)

show: source
	@tools/show "$(AT)"

check: all
	$(PYTHON) tests/source.py
	$(PYTHON) tests/boot.py "$(QEMU)"
	bash tests/completion.sh

clean:
	$(RM) -r build/c-host build/c-qemu build/x86-qemu build/platform

help:
	@cat tools/help

.PHONY: build-c build-c-qemu build-x86 boot-c boot-c-qemu boot-x86
.PHONY: debug-c debug-c-qemu debug-x86 attach-c-qemu attach-x86

build-c: build/c-host/unix
build-c-qemu: build/c-qemu/unix.elf
build-x86: build/x86-qemu/unix.elf

boot-c: build/c-host/unix
	@./$<

boot-c-qemu: build/c-qemu/unix.elf
	@QEMU="$(QEMU)" platform/qemu "$<"

boot-x86: build/x86-qemu/unix.elf
	@QEMU="$(QEMU)" platform/qemu "$<"

debug-c: build/c-host/unix
	@$(GDB) -q -ex 'break orig' -ex run "$<"

debug-c-qemu: build/c-qemu/unix.elf
	@QEMU="$(QEMU)" GDB_PORT="$(GDB_PORT)" platform/qemu --debug "$<"

debug-x86: build/x86-qemu/unix.elf
	@QEMU="$(QEMU)" GDB_PORT="$(GDB_PORT)" platform/qemu --debug "$<"

attach-c-qemu: build/c-qemu/unix.elf
	@$(GDB) -q -ex 'target remote 127.0.0.1:$(GDB_PORT)' -ex 'hbreak orig' -ex continue "$<"

attach-x86: build/x86-qemu/unix.elf
	@$(GDB) -q -ex 'target remote 127.0.0.1:$(GDB_PORT)' -ex 'hbreak orig' -ex continue "$<"

include platform/platform.mk
include tools/pdp7.mk


.PHONY: db
db: ; @cat -- README.md
