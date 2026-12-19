"""Print a short summary of an ELF executable header."""

import argparse
import json
import struct
from pathlib import Path


MACHINE_NAMES = {3: "x86", 40: "ARM", 62: "x86-64", 183: "AArch64", 243: "RISC-V"}


def inspect_header(header: bytes) -> dict[str, int | str]:
    if len(header) < 16 or header[:4] != b"\x7fELF":
        raise ValueError("expected an ELF identification header")
    layouts = {1: (32, "I", 52), 2: (64, "Q", 64)}
    encodings = {1: ("little", "<"), 2: ("big", ">")}
    try:
        bits, word, header_size = layouts[header[4]]
        byte_order, endian = encodings[header[5]]
    except KeyError as exc:
        raise ValueError("unsupported ELF class or byte order") from exc
    if header[6] != 1 or len(header) < header_size:
        raise ValueError("unsupported version or truncated ELF header")
    _, machine, version, entry = struct.unpack_from(endian + "HHI" + word, header, 16)
    if version != 1:
        raise ValueError("unsupported ELF header version")
    return {
        "bits": bits,
        "byte_order": byte_order,
        "machine": machine,
        "architecture": MACHINE_NAMES.get(machine, "unknown"),
        "entry_address": hex(entry),
    }


def main() -> None:
    parser = argparse.ArgumentParser(description=__doc__)
    parser.add_argument("executable", type=Path)
    arguments = parser.parse_args()
    try:
        with arguments.executable.open("rb") as executable:
            result = inspect_header(executable.read(64))
    except (ValueError, OSError) as exc:
        parser.exit(1, f"{parser.prog}: {exc}\n")
    print(json.dumps(result, indent=2))


if __name__ == "__main__":
    main()
