#!/usr/bin/env python3
"""Combine a decrypted IPA you supply with the PoyoTube package.

    python tools/make_ipa.py APP.ipa PoyoTube.deb OUT.ipa [--name NAME] [--icon PICTURE] [--info KEY=VALUE] [--drop-extensions]

The input is never changed. The result is not signed: a sideloading tool signs it with your Apple ID.
The app shows as PoyoTube unless --name says otherwise. Use --drop-extensions with a free Apple account: every
extension (widgets, share sheet, notifications) uses up one of the few app IDs such an account may register. Keep the result to yourself; the app is not yours to share.
"""
import argparse, io, lzma, os, plistlib, re, shutil, struct, subprocess, sys, tarfile, zipfile

LIB = 'PoyoTube.dylib'
LOAD_PATH = '@executable_path/Frameworks/' + LIB
LC_LOAD_DYLIB, LC_SEGMENT_64, LC_ID_DYLIB, LC_ENCRYPTION_INFO_64 = 0xC, 0x19, 0xD, 0x2C
ICON = 'PoyoTubeIcon'
ICON_FILES = {'20x20@2x': 40, '20x20@3x': 60, '29x29@2x': 58, '29x29@3x': 87, '40x40@2x': 80, '40x40@3x': 120, '60x60@2x': 120, '60x60@3x': 180,
              '20x20~ipad': 20, '20x20@2x~ipad': 40, '29x29~ipad': 29, '29x29@2x~ipad': 58, '40x40~ipad': 40, '40x40@2x~ipad': 80,
              '76x76@2x~ipad': 152, '83.5x83.5@2x~ipad': 167}
DYLIB_COMMANDS = {0xC, 0x80000018, 0x8000001F, 0x80000023}


def fail(message):
    sys.exit('error: ' + message)


def deb_library(path):
    data = open(path, 'rb').read()
    if data[:8] != b'!<arch>\n':
        fail('not a .deb file: ' + path)
    at = 8
    while at + 60 <= len(data):
        name, size = data[at:at + 16].decode().strip().rstrip('/'), int(data[at + 48:at + 58])
        body, at = data[at + 60:at + 60 + size], at + 60 + size + (size & 1)
        if not name.startswith('data.tar'):
            continue
        if name.endswith(('.lzma', '.xz')):
            body = lzma.decompress(body)
        elif name.endswith('.zst'):
            body = subprocess.run(['zstd', '-dc'], input=body, stdout=subprocess.PIPE, check=True).stdout
        with tarfile.open(fileobj=io.BytesIO(body)) as tar:
            found = [m for m in tar.getmembers() if m.isfile() and m.name.endswith('/' + LIB)]
            if len(found) != 1:
                fail(f'expected one {LIB} in the package, found {len(found)}')
            return tar.extractfile(found[0]).read()
    fail('the package has no data archive')


def commands(binary):
    if binary[:4] != b'\xcf\xfa\xed\xfe' or struct.unpack_from('<I', binary, 4)[0] != 0x0100000C:
        fail('expected a single-architecture arm64 binary')
    at = 32
    for _ in range(struct.unpack_from('<I', binary, 16)[0]):
        kind, size = struct.unpack_from('<II', binary, at)
        if size < 8:
            fail('damaged load commands')
        yield kind, at, size
        at += size


def dylib_name(binary, at, size):
    start = at + struct.unpack_from('<I', binary, at + 8)[0]
    return bytes(binary[start:at + size]).split(b'\0')[0].decode()


def linked(binary):
    return [dylib_name(binary, at, size) for kind, at, size in commands(binary) if kind in DYLIB_COMMANDS]


def add_library(binary):
    binary = bytearray(binary)
    if LOAD_PATH in linked(binary):
        fail('PoyoTube is already in this app')
    first = len(binary)
    for kind, at, _ in commands(binary):
        if kind == LC_ENCRYPTION_INFO_64 and struct.unpack_from('<I', binary, at + 16)[0]:
            fail('this app is still encrypted, so nothing can be added to it')
        if kind == LC_SEGMENT_64:
            for i in range(struct.unpack_from('<I', binary, at + 64)[0]):
                offset = struct.unpack_from('<I', binary, at + 72 + 80 * i + 48)[0]
                if offset:
                    first = min(first, offset)
    count, used = struct.unpack_from('<II', binary, 16)
    path = LOAD_PATH.encode() + b'\0'
    size = (24 + len(path) + 7) & ~7
    end = 32 + used
    if end + size > first or any(binary[end:end + size]):
        fail('no free room in the header for another library')
    binary[end:end + size] = struct.pack('<6I', LC_LOAD_DYLIB, size, 24, 2, 0x10000, 0x10000) + path.ljust(size - 24, b'\0')
    struct.pack_into('<II', binary, 16, count + 1, used + size)
    return bytes(binary)


def icons(path):
    """Square, opaque PNGs in every size the Home Screen, Settings and Spotlight ask for."""
    try:
        from PIL import Image
    except ImportError:
        fail('--icon needs Pillow: pip install pillow')
    picture = Image.open(path).convert('RGB')
    if picture.width != picture.height or picture.width < 180:
        fail('the icon must be square and at least 180 pixels wide')
    result = {}
    for suffix, size in ICON_FILES.items():
        data = io.BytesIO()
        picture.resize((size, size), Image.LANCZOS).save(data, 'PNG')
        result[ICON + suffix + '.png'] = data.getvalue()
    return result


def with_icon(raw):
    """The named icon in the asset catalogue would win over loose files, so the primary entry is replaced whole."""
    info = plistlib.loads(raw)
    for key, sizes in (('CFBundleIcons', ('20x20', '29x29', '40x40', '60x60')), ('CFBundleIcons~ipad', ('20x20', '29x29', '40x40', '76x76', '83.5x83.5'))):
        info.setdefault(key, {})['CFBundlePrimaryIcon'] = {'CFBundleIconFiles': [ICON + s for s in sizes]}
    return plistlib.dumps(info, fmt=plistlib.FMT_BINARY if raw.startswith(b'bplist') else plistlib.FMT_XML, sort_keys=False)


def renamed(raw, name, always):
    """Change only the visible name; the internal names and IDs are used by the app itself."""
    info = plistlib.loads(raw)
    if not always and info.get('CFBundleDisplayName') != 'YouTube':
        return raw
    info['CFBundleDisplayName'] = name
    return plistlib.dumps(info, fmt=plistlib.FMT_BINARY if raw.startswith(b'bplist') else plistlib.FMT_XML, sort_keys=False)


def with_text(raw, extra):
    info = plistlib.loads(raw)
    if taken := info.keys() & extra.keys():
        fail('the app already has ' + ', '.join(sorted(taken)))
    return plistlib.dumps({**info, **extra}, fmt=plistlib.FMT_BINARY if raw.startswith(b'bplist') else plistlib.FMT_XML, sort_keys=False)


def main():
    parser = argparse.ArgumentParser(description=__doc__, formatter_class=argparse.RawDescriptionHelpFormatter,
                                     fromfile_prefix_chars='@')   # @FILE reads more arguments, one a line, so that a secret stays off the command line
    for argument in ('source', 'package', 'target'):
        parser.add_argument(argument)
    parser.add_argument('--name', default='PoyoTube')
    parser.add_argument('--icon', help='square picture to use as the app icon')
    parser.add_argument('--info', action='append', default=[], metavar='KEY=VALUE', help='text to add to the app\'s Info.plist')
    parser.add_argument('--drop-extensions', action='store_true')
    options = parser.parse_args()
    source, package, target = options.source, options.package, options.target
    extra = dict(each.split('=', 1) for each in options.info if '=' in each)
    if len(extra) != len(options.info):
        fail('--info needs KEY=VALUE, and each key once')
    if os.path.exists(target):
        fail('the output file already exists: ' + target)
    library = deb_library(package)
    pictures = icons(options.icon) if options.icon else {}
    outside = [n for n in linked(library) if not n.startswith(('/usr/lib/', '/System/Library/')) and LIB not in n]
    if outside:
        fail('the package needs libraries that a sideloaded app does not have: ' + ', '.join(outside))
    partial = target + '.partial'
    try:
        with zipfile.ZipFile(source) as src, zipfile.ZipFile(partial, 'w', zipfile.ZIP_DEFLATED, compresslevel=6) as dst:
            apps = {m.group(1) for n in src.namelist() if (m := re.match(r'(Payload/[^/]+\.app/)', n))}
            if len(apps) != 1:
                fail('expected exactly one app in the IPA')
            app = apps.pop()
            program = app + plistlib.loads(src.read(app + 'Info.plist'))['CFBundleExecutable']
            for item in src.infolist():
                inside = item.filename[len(app):] if item.filename.startswith(app) else None
                if inside is None or (options.drop_extensions and inside.startswith(('PlugIns/', 'Extensions/'))):
                    continue
                if inside == 'Frameworks/' + LIB:
                    fail('PoyoTube is already in this app')
                if item.filename == program:
                    dst.writestr(item, add_library(src.read(item)), zipfile.ZIP_DEFLATED)
                    continue
                if re.fullmatch(r'((PlugIns|Extensions)/[^/]+\.appex/)?Info\.plist', inside):
                    info = renamed(src.read(item), options.name, inside == 'Info.plist')
                    if inside == 'Info.plist':
                        info = with_text(with_icon(info) if pictures else info, extra)
                    dst.writestr(item, info, zipfile.ZIP_DEFLATED)
                    continue
                with src.open(item) as r, dst.open(item, 'w') as w:
                    shutil.copyfileobj(r, w, 1 << 20)
            for name, data, mode in [('Frameworks/' + LIB, library, 0o100755)] + [(n, d, 0o100644) for n, d in pictures.items()]:
                entry = zipfile.ZipInfo(app + name, (2026, 1, 1, 0, 0, 0))
                entry.create_system, entry.external_attr = 3, mode << 16
                dst.writestr(entry, data, zipfile.ZIP_DEFLATED)
        os.replace(partial, target)
    finally:
        if os.path.exists(partial):
            os.remove(partial)
    print('wrote', target)


if __name__ == '__main__':
    main()
