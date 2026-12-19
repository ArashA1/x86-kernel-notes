CROSS_COMPILE ?= i686-elf-
CC = $(CROSS_COMPILE)gcc
LD = $(CROSS_COMPILE)ld
QEMU ?= qemu-system-i386

CPPFLAGS = -Ikernel -nostdinc
CFLAGS = -m32 -std=gnu89 -ffreestanding -fno-builtin -fno-stack-protector -fno-pie -fcommon -g -Wall
ASFLAGS = -m32 -ffreestanding -fno-pie -g
KERNEL_C = $(wildcard kernel/*.c kernel/*/*.c)
KERNEL_ASM = $(filter-out kernel/boot.S,$(wildcard kernel/*.S kernel/*/*.S))
OBJECTS = build/kernel/boot.o $(patsubst %.c,build/%.o,$(KERNEL_C)) $(patsubst %.S,build/%.o,$(KERNEL_ASM))
DEPS = $(OBJECTS:.o=.d)

.PHONY: all run
all: build/kernel.elf

build/kernel.elf: $(OBJECTS)
	$(LD) -m elf_i386 -static -Ttext=0x400000 -e start -o $@ $(OBJECTS)

build/%.o: %.c
	@mkdir -p $(dir $@)
	$(CC) $(CPPFLAGS) $(CFLAGS) -MMD -MP -c $< -o $@

build/%.o: %.S
	@mkdir -p $(dir $@)
	$(CC) $(CPPFLAGS) $(ASFLAGS) -MMD -MP -c $< -o $@

run:
	$(QEMU) -drive file=images/disk.img,format=raw,if=ide -snapshot

-include $(DEPS)
