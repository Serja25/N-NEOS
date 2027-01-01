"""Check actual Android release DEX files, independent of Flutter widget tests."""
import struct
import sys
import zipfile


def definitions(dex):
    def u32(offset):
        return struct.unpack_from("<I", dex, offset)[0]

    def name(index):
        type_index = u32(u32(68) + index * 4)
        start = u32(u32(60) + type_index * 4)
        while dex[start] & 128:
            start += 1
        start += 1
        return dex[start:dex.index(b'\0', start)]

    for i in range(u32(96)):
        yield name(u32(u32(100) + i * 32))


def check(apk):
    registered = b'Lio/flutter/plugins/GeneratedPluginRegistrant;'
    required = [b'SharedPreferencesPlugin', b'FlutterSecureStoragePlugin',
                b'FlutterWireguardTunnelPlugin', b'MobileScannerPlugin']
    with zipfile.ZipFile(apk) as archive:
        if archive.testzip() is not None:
            raise SystemExit('Damaged APK')
        for filename in archive.namelist():
            if not (filename.startswith('classes') and filename.endswith('.dex')):
                continue
            dex = archive.read(filename)
            if registered in dex and registered in definitions(dex):
                for plugin in required:
                    if not any(plugin in s for s in dex.split(b'\0') if b'Error registering plugin ' in s):
                        raise SystemExit('Missing Android registration: ' + plugin.decode())
                print(filename, 'Android plugin registrations:', dex.count(b'Error registering plugin '))
                return
    raise SystemExit('Missing GeneratedPluginRegistrant class in APK')


if __name__ == '__main__':
    check(sys.argv[1])
