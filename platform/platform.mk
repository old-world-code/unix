# One set of C files, with either the host terminal or a serial port.
host_unix := build/c-host/unix
c_guest := build/c-qemu/unix.elf
x86_guest := build/x86-qemu/unix.elf

c_sources := $(wildcard unix-in-c/*.c)
x86_sources := $(wildcard unix-in-x86/*.S)
host_objects := $(c_sources:unix-in-c/%.c=build/c-host/%.o) build/c-host/host.o build/c-host/disk.o
c_objects := $(c_sources:unix-in-c/%.c=build/c-qemu/%.o)
x86_objects := $(x86_sources:unix-in-x86/%.S=build/x86-qemu/%.o)
guest_objects := $(addprefix build/platform/,start.o guest.o disk.o)
guest_assembly := $(x86_objects) build/platform/start.o build/platform/disk.o

platform_cppflags := -I. -Iplatform
debug_cflags := -std=c11 -O0 -g3 -Wall -Wextra -Wpedantic -fno-omit-frame-pointer
guest_cflags := -m32 -march=i386 -mstackrealign -ffreestanding -fno-pic -fno-pie -fno-stack-protector

$(host_unix): $(host_objects)
	$(CC) $(LDFLAGS) $^ $(LDLIBS) -o $@

$(c_guest): $(guest_objects) $(c_objects) platform/guest.ld
	$(LD) -m elf_i386 --build-id=none -T platform/guest.ld $(filter %.o,$^) -o $@

$(x86_guest): $(guest_objects) $(x86_objects) platform/guest.ld
	$(LD) -m elf_i386 --build-id=none -T platform/guest.ld $(filter %.o,$^) -o $@

$(c_sources:unix-in-c/%.c=build/c-host/%.o): build/c-host/%.o: unix-in-c/%.c
build/c-host/host.o: platform/host.c

$(filter-out %/disk.o,$(host_objects)):
	@mkdir -p $(@D)
	$(CC) $(CPPFLAGS) $(platform_cppflags) $(CFLAGS) $(debug_cflags) -MMD -MP -c $< -o $@

$(c_objects): build/c-qemu/%.o: unix-in-c/%.c
build/platform/guest.o: platform/guest.c

$(c_objects) build/platform/guest.o:
	@mkdir -p $(@D)
	$(CC) $(CPPFLAGS) $(platform_cppflags) $(CFLAGS) $(debug_cflags) $(guest_cflags) -MMD -MP -c $< -o $@

$(x86_objects): build/x86-qemu/%.o: unix-in-x86/%.S
build/platform/start.o: platform/start.S
build/platform/disk.o build/c-host/disk.o: disk/v0.S

$(guest_assembly): assembly_cppflags := -m32
$(guest_assembly): assembly_asflags := --32

# Use GNU as for the hand-written sources, whichever compiler runs CPP.
$(guest_assembly) build/c-host/disk.o:
	@mkdir -p $(@D)
	$(CC) $(CPPFLAGS) $(platform_cppflags) $(assembly_cppflags) -E -MMD -MP -MT $@ -MF $(@:.o=.d) $< -o $(@:.o=.s)
	$(AS) $(ASFLAGS) $(assembly_asflags) --gdwarf-4 $(@:.o=.s) -o $@

-include $(host_objects:.o=.d) $(c_objects:.o=.d) $(x86_objects:.o=.d) $(guest_objects:.o=.d)
