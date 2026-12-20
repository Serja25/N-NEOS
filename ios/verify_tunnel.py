"""Validate the NEOS packet tunnel in an unsigned iPhone app or exported IPA."""
import plistlib
import posixpath
import struct
import sys
import zipfile
from pathlib import Path


def require(condition, reason):
    if not condition:
        raise SystemExit("VPN extension: " + reason)


EXTENSION = "PlugIns/WireGuardTunnel.appex"


def framework_directories(paths):
    # In the extension executable both tokens refer to the .appex directory.
    # Use POSIX paths even when reading an IPA on Windows.
    for path in paths:
        token, _, suffix = path.partition("/")
        if token in ("@executable_path", "@loader_path"):
            directory = posixpath.normpath(posixpath.join(EXTENSION, suffix))
            if directory in ("Frameworks", EXTENSION + "/Frameworks"):
                yield directory


def inspect_binary(data, present):
    require(len(data) >= 32, "truncated Mach-O header")
    if data.startswith(b"\xca\xfe\xba\xbe"):
        count = struct.unpack_from(">I", data, 4)[0]
        require(0 < count <= (len(data) - 8) // 20, "invalid architecture table")
        for i in range(count):
            off, length = struct.unpack_from(">II", data, 16 + 20 * i)
            require(off >= 8 + count * 20 and off + length <= len(data), "invalid architecture")
            inspect_binary(data[off:off + length], present)
        return
    require(data[:4] == b"\xcf\xfa\xed\xfe", "expected 64-bit Mach-O")
    paths, deps = set(), set()
    offset = 32
    count, size_of_commands = struct.unpack_from("<II", data, 16)
    end = offset + size_of_commands
    require(end <= len(data), "truncated load commands")
    for _ in range(count):
        require(offset + 8 <= end, "truncated load command")
        command, size = struct.unpack_from("<II", data, offset)
        require(size >= 8 and offset + size <= end, "invalid load command")
        if command in (0x8000001C, 0xC, 0x8000001F):
            require(size >= 12, "invalid library command")
            start = struct.unpack_from("<I", data, offset + 8)[0]
            require(12 <= start < size, "invalid library name offset")
            text = data[offset + start:offset + size].split(b"\0")[0].decode()
            (paths if command == 0x8000001C else deps).add(text)
        offset += size
    require(offset == end, "load command count does not match header")
    directories = set(framework_directories(paths))
    frameworks = sorted(d for d in deps if d.startswith("@rpath/") and ".framework/" in d)
    missing = []
    for dependency in frameworks:
        relative = dependency[len("@rpath/"):]
        require(not {"", ".", ".."}.intersection(relative.split("/")), "invalid framework path")
        if not any(present(folder + "/" + relative) for folder in directories):
            missing.append(dependency)
    require(not missing, "unresolved frameworks: " + ", ".join(missing))
    require("Frameworks" in directories, "missing parent app Frameworks runpath")


def verify(read, present):
    root = EXTENSION + "/"
    app = plistlib.loads(read("Info.plist"))
    require(app.get("NSSupportsLiveActivities") is True, "Live Activities not enabled")
    widget_root = "PlugIns/NeosActivity.appex/"
    widget = plistlib.loads(read(widget_root + "Info.plist"))
    require(widget["CFBundleIdentifier"] == app["CFBundleIdentifier"] + ".NeosActivity",
            "Live Activity bundle identifiers do not match")
    require(widget["NSExtension"]["NSExtensionPointIdentifier"] == "com.apple.widgetkit-extension",
            "wrong Live Activity extension type")
    require(present(widget_root + widget["CFBundleExecutable"]), "Live Activity executable missing")
    ext = plistlib.loads(read(root + "Info.plist"))
    for component in (widget, ext):
        for field in ("CFBundleVersion", "CFBundleShortVersionString"):
            require(component[field] == app[field], f"{field} differs from Runner")
    require(app["CFBundleIdentifier"] and not app["CFBundleIdentifier"].startswith("com.example."),
            "Runner requires a non-placeholder bundle identifier")
    require(ext["CFBundleIdentifier"] == app["CFBundleIdentifier"] + ".WireGuardTunnel",
            "bundle identifiers do not match")
    attrs = ext["NSExtension"]
    require(attrs["NSExtensionPointIdentifier"] == "com.apple.networkextension.packet-tunnel",
            "wrong extension type")
    require(attrs["NSExtensionPrincipalClass"] == "WireGuardTunnel.PacketTunnelProvider",
            "wrong provider class")
    binary = read(root + ext["CFBundleExecutable"])
    inspect_binary(binary, present)
    require(b"flutter_wireguard_tunnel.watchdog" not in binary and
            b"no app behind the tunnel, stopping" not in binary,
            "extension still stops when iOS suspends the app")
    # SwiftPM normally links the plugin into Runner. Check the separate
    # framework as well when the app is built via CocoaPods.
    plugin = "Frameworks/flutter_wireguard_tunnel.framework/flutter_wireguard_tunnel"
    for executable in [app["CFBundleExecutable"]] + ([plugin] if present(plugin) else []):
        require(b"back in front with the tunnel down" not in read(executable),
                "Runner still controls VPN lifetime on launch and exit")
    print("Packet tunnel packaging checks passed. Verify entitlements after signing.")


if __name__ == "__main__":
    path = Path(sys.argv[1])
    if path.is_dir():
        verify(lambda name: (path / name).read_bytes(),
               lambda name: (path / name).is_file() and (path / name).stat().st_size > 0)
    else:
        with zipfile.ZipFile(path) as ipa:
            prefix = "Payload/Runner.app/"
            files = {f.filename for f in ipa.infolist() if f.file_size and not f.is_dir()}
            verify(lambda name: ipa.read(prefix + name), lambda name: prefix + name in files)
