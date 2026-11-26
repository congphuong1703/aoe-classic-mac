import struct
import sys

MAGIC = b"MSCF\0\0\0\0"


def carve(src, dest):
    data = open(src, "rb").read()
    i = data.find(MAGIC)
    while i >= 0:
        size = struct.unpack_from("<I", data, i + 8)[0]
        if data[i + 24:i + 26] == b"\x03\x01" and i + size <= len(data):
            open(dest, "wb").write(data[i:i + size])
            return 0
        i = data.find(MAGIC, i + 4)
    return 1


if __name__ == "__main__":
    sys.exit(carve(sys.argv[1], sys.argv[2]))
