"""Extract every Script/LocalScript/ModuleScript from a binary Roblox place (.rbxl) into .lua files.

Usage: python export_scripts.py <place.rbxl> <output src dir>

File naming follows the Rojo convention:
  Script      -> Name.server.lua
  LocalScript -> Name.client.lua
  ModuleScript-> Name.lua
"""
import os
import struct
import sys

import lz4.block
import zstandard

SCRIPT_SUFFIX = {"Script": ".server.lua", "LocalScript": ".client.lua", "ModuleScript": ".lua"}
ZSTD_MAGIC = b"\x28\xb5\x2f\xfd"


class Reader:
    def __init__(self, data: bytes):
        self.data, self.pos = data, 0

    def take(self, n: int) -> bytes:
        out = self.data[self.pos:self.pos + n]
        self.pos += n
        return out

    def u8(self) -> int:
        return self.take(1)[0]

    def u32(self) -> int:
        return struct.unpack("<I", self.take(4))[0]

    def string(self) -> bytes:
        return self.take(self.u32())

    def interleaved_i32(self, count: int) -> list:
        raw = self.take(count * 4)
        values = []
        for j in range(count):
            u = (raw[j] << 24) | (raw[count + j] << 16) | (raw[2 * count + j] << 8) | raw[3 * count + j]
            values.append((u >> 1) ^ -(u & 1))  # untransform zigzag
        return values

    def referents(self, count: int) -> list:
        out, acc = [], 0
        for v in self.interleaved_i32(count):
            acc += v
            out.append(acc)
        return out


def chunks(data: bytes):
    pos = 32  # header
    while pos < len(data):
        name = data[pos:pos + 4]
        compressed, uncompressed = struct.unpack("<II", data[pos + 4:pos + 12])
        pos += 16
        if compressed == 0:
            body = data[pos:pos + uncompressed]
            pos += uncompressed
        else:
            raw = data[pos:pos + compressed]
            pos += compressed
            if raw[:4] == ZSTD_MAGIC:
                body = zstandard.ZstdDecompressor().decompress(raw, max_output_size=uncompressed)
            else:
                body = lz4.block.decompress(raw, uncompressed_size=uncompressed)
        yield name, body
        if name == b"END\x00":
            break


def main(place_path: str, out_dir: str):
    data = open(place_path, "rb").read()
    assert data[:8] == b"<roblox!", "not a binary Roblox place file"

    class_of_id, ids_of_class = {}, {}
    names, sources, class_of, parent = {}, {}, {}, {}

    for name, body in chunks(data):
        r = Reader(body)
        if name == b"INST":
            class_id = r.u32()
            class_name = r.string().decode()
            r.u8()  # object format
            count = r.u32()
            refs = r.referents(count)
            class_of_id[class_id] = class_name
            ids_of_class[class_id] = refs
            for ref in refs:
                class_of[ref] = class_name
        elif name == b"PROP":
            class_id = r.u32()
            prop = r.string().decode()
            type_id = r.u8()
            if prop in ("Name", "Source") and type_id == 0x01:  # String
                for ref in ids_of_class[class_id]:
                    value = r.string()
                    (names if prop == "Name" else sources)[ref] = value
        elif name == b"PRNT":
            r.u8()
            count = r.u32()
            children = r.referents(count)
            parents = r.referents(count)
            for c, p in zip(children, parents):
                parent[c] = p

    def path_of(ref):
        parts = []
        while ref in names and ref != -1:
            parts.append(names[ref].decode("utf-8", "replace"))
            ref = parent.get(ref, -1)
        return list(reversed(parts))

    written = []
    for ref, cls in class_of.items():
        if cls not in SCRIPT_SUFFIX or ref not in sources:
            continue
        parts = path_of(ref)
        if parts[0] in ("Workspace", "Players", "CoreGui"):
            continue  # only service-level game scripts
        folder = os.path.join(out_dir, *parts[:-1])
        os.makedirs(folder, exist_ok=True)
        target = os.path.join(folder, parts[-1] + SCRIPT_SUFFIX[cls])
        with open(target, "wb") as f:
            f.write(sources[ref])
        written.append((os.path.relpath(target, out_dir), len(sources[ref])))

    for path, size in sorted(written):
        print(f"{size:7d}  {path}")
    print(f"{len(written)} scripts")


if __name__ == "__main__":
    main(sys.argv[1], sys.argv[2])
