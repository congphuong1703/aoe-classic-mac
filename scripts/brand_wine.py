import plistlib
import sys

# The Wine loader embeds its Info.plist in a fixed-size __TEXT,__info_plist section;
# macOS reads the Dock/menu name from there, so it is rewritten in place and padded.


def brand(path, name, bundle_id):
    data = bytearray(open(path, "rb").read())
    start = data.find(b"<?xml")
    end = data.find(b"</plist>", start)
    if start < 0 or end < 0:
        raise SystemExit("embedded Info.plist not found")
    end += len(b"</plist>")
    while end < len(data) and data[end] in (0x0A, 0x20):
        end += 1
    capacity = end - start

    info = plistlib.loads(bytes(data[start:end]))
    info["CFBundleName"] = name
    info["CFBundleIdentifier"] = bundle_id
    info.pop("CFBundleDisplayName", None)
    blob = plistlib.dumps(info, fmt=plistlib.FMT_XML, sort_keys=False)
    blob = blob.replace(
        b'<!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">\n', b""
    ).replace(b"\t", b"")
    if len(blob) > capacity:
        raise SystemExit("branded Info.plist does not fit (%d > %d)" % (len(blob), capacity))

    data[start:end] = blob + b" " * (capacity - len(blob))
    open(path, "wb").write(data)


if __name__ == "__main__":
    brand(sys.argv[1], sys.argv[2], sys.argv[3])
