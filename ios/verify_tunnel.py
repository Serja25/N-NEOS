"""Validate the NEOS packet tunnel in an unsigned iPhone app or exported IPA."""
import plistlib
import struct
import sys
import zipfile
from pathlib import Path


def require(condition, reason):
    if not condition:
        raise SystemExit("VPN extension: " + reason)


def inspect_binary(data):
    if data.startswith(b"\xca\xfe\xba\xbe"):
        for i in range(struct.unpack_from(">I", data, 4)[0]):
            off, length = struct.unpack_from(">II", data, 16 + 20 * i)
            inspect_binary(data[off:off + length])
        return
    require(data[:4] == b"\xcf\xfa\xed\xfe", "expected 64-bit Mach-O")
    paths, deps = set(), set()
    offset = 32
    for _ in range(struct.unpack_from("<I", data, 16)[0]):
        command, size = struct.unpack_from("<II", data, offset)
        require(size >= 8 and offset + size <= len(data), "invalid load command")
        if command in (0x8000001C, 0xC, 0x8000001F):
            start = struct.unpack_from("<I", data, offset + 8)[0]
            text = data[offset + start:offset + size].split(b"\0")[0].decode()
            (paths if command == 0x8000001C else deps).add(text)
        offset += size
    frameworks = sorted(d for d in deps if d.startswith("@rpath/") and ".framework/" in d)
    require(not frameworks, "unexpected dynamic app dependencies: " + ", ".join(frameworks))
    require("@executable_path/../../Frameworks" in paths, "missing parent app Frameworks runpath")


def verify(read):
    root = "PlugIns/WireGuardTunnel.appex/"
    app = plistlib.loads(read("Info.plist"))
    ext = plistlib.loads(read(root + "Info.plist"))
    require(ext["CFBundleIdentifier"] == app["CFBundleIdentifier"] + ".WireGuardTunnel",
            "bundle identifiers do not match")
    attrs = ext["NSExtension"]
    require(attrs["NSExtensionPointIdentifier"] == "com.apple.networkextension.packet-tunnel",
            "wrong extension type")
    require(attrs["NSExtensionPrincipalClass"] == "WireGuardTunnel.PacketTunnelProvider",
            "wrong provider class")
    inspect_binary(read(root + ext["CFBundleExecutable"]))
    print("Packet tunnel packaging checks passed. Verify entitlements after signing.")


if __name__ == "__main__":
    path = Path(sys.argv[1])
    if path.is_dir():
        verify(lambda name: (path / name).read_bytes())
    else:
        with zipfile.ZipFile(path) as ipa:
            verify(lambda name: ipa.read("Payload/Runner.app/" + name))

