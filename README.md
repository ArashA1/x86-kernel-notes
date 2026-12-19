# 32-bit x86 Operating System and Linux RTC Driver

[![Build and Verify](https://github.com/ArashA1/x86-operating-system/actions/workflows/build.yml/badge.svg)](https://github.com/ArashA1/x86-operating-system/actions/workflows/build.yml)

I worked on a bootable 32-bit x86 operating system written in C and x86 assembly, alongside a separate Linux real-time clock (RTC) driver extension implemented in x86 assembly.

## Repository Layout

| Path | Contents |
|---|---|
| [`kernel/`](kernel) | Boot entry, GDT/IDT descriptor tables, paging, interrupt handlers, PIT/RTC/keyboard drivers, process control blocks, system calls, read-only filesystem, and multi-terminal support. |
| [`userspace/`](userspace) | Shell, file utilities (`ls`, `cat`, `grep`), syscall wrappers, and test programs. |
| [`programs/fish/`](programs/fish) | Animation program built against the OS syscall interface. |
| [`images/`](images) | Archived kernel ELF, filesystem image, and bootable disk image. |
| [`rtc-driver/`](rtc-driver) | Separate Linux RTC driver project implementing a Missile Command game loop, linked-list projectile updates, fixed-point motion, and VGA text-mode rendering in x86 assembly (`mp1.S`). |
| [`elf_info.py`](elf_info.py) | Standalone ELF header inspector (architecture, byte order, entry address). |
| [`tests/`](tests) | Unit tests for `elf_info.py` and Multiboot v1 header validation against `images/kernel.elf`. |

The retained upstream license is in [`LICENSE`](LICENSE). Third-party helper attribution is preserved inside [`rtc-driver/vga.c`](rtc-driver/vga.c).

## Operating System Kernel

- **Memory management** — 4 MB kernel page, 4 KB page tables for user/video mappings, and per-terminal video buffer remapping.
- **Interrupts and drivers** — IDT setup, 8259 PIC masking, PIT scheduling, RTC periodic interrupts, and keyboard scancode translation.
- **Processes and system calls** — PCBs, `execute`/`halt`, `read`/`write`/`open`/`close`, `getargs`, `vidmap`, and kernel-to-user transitions.
- **Filesystem and terminals** — Read-only inode/data-block filesystem and multiple interactive terminals.

### Debugging Notes

| Symptom | Fix |
|---|---|
| Keyboard stopped responding after a terminal switch | Acknowledge the keyboard interrupt on the switch path so the 8259 can deliver subsequent IRQs. |
| Typed characters appeared in the wrong terminal | Temporarily map the visible terminal's video buffer during keyboard output, then restore the active terminal's mapping. |
| A new process resolved the wrong parent | Read the active process ID stored for that terminal. |

## Linux RTC Driver (x86 Assembly)

[`rtc-driver/mp1.S`](rtc-driver/mp1.S) implements the RTC interrupt tasklet and `ioctl` dispatch (`RTC_STARTGAME`, `RTC_ADDMISSILE`, `RTC_MOVEXHAIRS`, `RTC_GETSTATUS`, `RTC_ENDGAME`) in AT&T-syntax 32-bit x86 assembly. It manages a dynamically allocated linked list of missiles using fixed-point 16.16 kinematics, checks explosion collisions, and draws directly to VGA text memory.

![Linux RTC x86 assembly Missile Command demo](rtc-driver/demo.png)

## Build, Test, and Boot

### Kernel Build

Requires GNU Make, a 32-bit i686 ELF GCC toolchain, and GNU `ld`.

```sh
make
```

On Linux with GCC's 32-bit multilib target installed:

```sh
make CC=gcc LD=ld
```

Output: `build/kernel.elf`.

### Linux RTC Driver Build

On Linux with `gcc-multilib`:

```sh
make -C rtc-driver CC=gcc CFLAGS="-m32 -Wall -g" LDFLAGS="-m32 -lm" utest
```

### Verification Tests

```sh
python3 -m unittest discover -s tests -v
python3 elf_info.py images/kernel.elf
```

GitHub Actions compiles both the 32-bit kernel and the 32-bit RTC driver harness on Ubuntu, inspects both built and archived ELF headers, and validates the Multiboot v1 header checksum. Interactive VGA boot testing requires QEMU on a desktop environment:

```sh
make run
```
