"""Unit tests for ELF header inspection and Multiboot verification."""

from pathlib import Path
import struct
import unittest

from elf_info import inspect_header

ROOT = Path(__file__).resolve().parents[1]
MULTIBOOT_MAGIC = 0x1BADB002


def _make_elf32_le(machine: int = 3, entry: int = 0x40000C) -> bytes:
    ident = b"\x7fELF" + bytes([1, 1, 1]) + b"\x00" * 9
    header = struct.pack("<HHII", 2, machine, 1, entry)
    return (ident + header).ljust(52, b"\x00")


def _make_elf64_be(machine: int = 183, entry: int = 0x40000000) -> bytes:
    ident = b"\x7fELF" + bytes([2, 2, 1]) + b"\x00" * 9
    header = struct.pack(">HHIQ", 2, machine, 1, entry)
    return (ident + header).ljust(64, b"\x00")


class TestElfInfo(unittest.TestCase):
    def test_synthetic_elf32_little_endian(self) -> None:
        info = inspect_header(_make_elf32_le())
        self.assertEqual(info["bits"], 32)
        self.assertEqual(info["byte_order"], "little")
        self.assertEqual(info["architecture"], "x86")
        self.assertEqual(info["entry_address"], "0x40000c")

    def test_synthetic_elf64_big_endian(self) -> None:
        info = inspect_header(_make_elf64_be())
        self.assertEqual(info["bits"], 64)
        self.assertEqual(info["byte_order"], "big")
        self.assertEqual(info["architecture"], "AArch64")
        self.assertEqual(info["entry_address"], "0x40000000")

    def test_rejects_invalid_magic_and_truncation(self) -> None:
        with self.assertRaises(ValueError):
            inspect_header(b"not an elf" * 8)
        with self.assertRaises(ValueError):
            inspect_header(_make_elf32_le()[:20])

    def test_archived_kernel_image_and_multiboot_header(self) -> None:
        kernel_path = ROOT / "images" / "kernel.elf"
        data = kernel_path.read_bytes()
        info = inspect_header(data[:64])
        self.assertEqual(info["bits"], 32)
        self.assertEqual(info["byte_order"], "little")
        self.assertEqual(info["architecture"], "x86")
        self.assertEqual(info["entry_address"], "0x40000c")

        # Multiboot spec requires a 4-byte-aligned header within the first 8 KiB
        # where magic + flags + checksum == 0 (mod 2^32).
        head = data[:8192]
        found_valid_multiboot = False
        for offset in range(0, len(head) - 12, 4):
            magic, flags, checksum = struct.unpack_from("<III", head, offset)
            if magic == MULTIBOOT_MAGIC and ((magic + flags + checksum) & 0xFFFFFFFF) == 0:
                found_valid_multiboot = True
                break
        self.assertTrue(found_valid_multiboot, "Valid Multiboot v1 header not found in kernel.elf")


if __name__ == "__main__":
    unittest.main()
