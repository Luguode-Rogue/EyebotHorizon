"""Build a non-localized FO4 plugin. Private staging cell and startup quest."""
import mmap
from pathlib import Path
import struct
import sys

def u32(value):
    return struct.pack("<I", value)

def sub(tag, value=b""):
    if isinstance(value, str):
        value = value.encode("utf-8") + b"\0"
    return tag + struct.pack("<H", len(value)) + value

def record(tag, fid, data, flags=0):
    return struct.pack("<4sIIIIHH", tag, len(data), flags, fid, 0, 131, 0) + data

def group(label, kind, body):
    if isinstance(label, int):
        label = u32(label)
    return struct.pack("<4sI4sIII", b"GRUP", len(body)+24, label, kind, 0, 0) + body

def warehouse(esm):
    pos = esm.find(b"EDID\x10\x00WoodCrate_Empty\x00")
    if pos < 24 or esm[pos-24:pos-20] != b"CONT" or esm[pos-12:pos-8] != u32(0x4424D):
        raise ValueError("Fallout4.esm storage template missing")
    end = pos + struct.unpack_from("<I", esm, pos-20)[0]
    data = sub(b"EDID", "EHL_Staging")
    while pos < end:
        tag, size = struct.unpack_from("<4sH", esm, pos)
        value = esm[pos+6:pos+6+size]
        if tag == b"FULL":
            data += sub(tag, "后勤作业中转箱")
        elif tag == b"DATA":
            data += sub(tag, bytes([value[0] & ~2]) + value[1:])
        elif tag in (b"OBND", b"MODL", b"MODT", b"SNAM", b"QNAM"):
            data += sub(tag, value)
        pos += 6+size
    return record(b"CONT", 0x3000801, data)

def build(esm, out):
    cell_id = 0x3000800
    cell = record(b"CELL", cell_id, sub(b"EDID", "EHL_Cell")+sub(b"DATA", b"\x01\x00"))
    box = record(b"REFR", 0x3000802, sub(b"EDID", "EHL_StagingRef") +
                 sub(b"NAME", u32(0x3000801)) + sub(b"DATA", bytes(24)), 0x400)
    children = group(cell_id, 6, group(cell_id, 8, box))
    cells = group(b"CELL", 0, group(8, 2, group(4, 3, cell + children)))
    script = b"EHL_Controller"
    vmad = struct.pack("<4H", 5, 2, 1, len(script)) + script + bytes(3)
    quest = record(b"QUST", 0x3000805, sub(b"EDID", "EHL_ControllerQuest") +
                   sub(b"VMAD", vmad) + sub(b"DNAM", b"\x11"+bytes(11)) +
                   sub(b"NEXT") + sub(b"ANAM", u32(0)))
    keys = record(b"FLST", 0x3000806, sub(b"EDID","EHL_SalvageTags") +
        b"".join(sub(b"LNAM",u32(0x1000000+i)) for i in (0x5227,0x5228,0x5229,0x5226,0x522A)))
    masters = ("Fallout4.esm","Z_Architect.esm","AutoLootEyebot.esp")
    header = record(b"TES4",0,sub(b"HEDR",struct.pack("<fII",1.0,13,0x807)) +
        b"".join(sub(b"MAST",m)+sub(b"DATA",bytes(8)) for m in masters),0x200)
    (out/"EyebotHorizon.esp").write_bytes(header+group(b"CONT",0,warehouse(esm))+cells+
        group(b"QUST",0,quest)+group(b"FLST",0,keys))
    (out/"Seq").mkdir(exist_ok=True)
    (out/"Seq/EyebotHorizon.seq").write_bytes(u32(0x3000805))

if __name__ == "__main__":
    with open(sys.argv[1], "rb") as stream, mmap.mmap(stream.fileno(), 0, access=mmap.ACCESS_READ) as esm:
        build(esm, Path(sys.argv[2]))
