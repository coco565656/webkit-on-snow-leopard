from pathlib import Path
import struct
import sys


def fix_archive(archive, offset_base):
    data = bytearray(archive.read_bytes())
    assert data.startswith(b"!<arch>\n")
    pos = 8
    changed = 0
    while pos < len(data):
        header = data[pos:pos + 60]
        assert header[58:60] == b"`\n"
        size = int(header[48:58])
        name = header[:16].strip()
        content = pos + 60
        if name.startswith(b"#1/"):
            content += int(name[3:])
        if data[content:content + 4] == b"\xfe\xed\xfa\xce":
            ncmds, = struct.unpack_from(">I", data, content + 16)
            command_offset = content + 28
            for _ in range(ncmds):
                command, length = struct.unpack_from(">II", data, command_offset)
                if command == 2:
                    symoff, count, stroff, strsize = struct.unpack_from(">IIII", data, command_offset + 8)
                    for index in range(count):
                        string_index, = struct.unpack_from(">I", data, content + symoff + index * 12)
                        start = content + stroff + string_index
                        if data[start:start + 9] == b"_main.eh\x00":
                            assert 0 < string_index < strsize - 8
                            unique = f"_q{offset_base + changed:06x}".encode()
                            assert len(unique) == 8
                            data[start:start + 8] = unique
                            changed += 1
                command_offset += length
        pos += 60 + size + (size & 1)
    assert pos == len(data) and changed
    archive.write_bytes(data)
    print(f"{archive.name}: {changed} synthetic unwind labels isolated")


for count, argument in enumerate(sys.argv[1:]):
    fix_archive(Path(argument), count * 0x20000)
