"""Puts every new release of the tweak into your own copy of the app and signs it with your own Apple certificate.

It looks at the newest release every five minutes, and at once when the webhook asks (see serve.py). GitHub never gets the app or
the certificate. /certs has Distribution.p12, its password in password.txt, and an ad hoc Distribution.mobileprovision.
"""
import base64
import datetime
import hashlib
import html
import json
import os
import pathlib
import plistlib
import re
import shutil
import subprocess
import sys
import tempfile
import time
import urllib.error
import urllib.parse
import urllib.request
import zipfile

REPO = 'DeoTime/PoyoTube'
# Its own, so that it installs next to the App Store's app and never replaces another one signed with the same profile.
BUNDLE = 'dev.poyotube.app'
APP = 'Payload/YouTube.app/'
LIBRARY = APP + 'Frameworks/PoyoTube.dylib'
FORMAT = 1   # raise it when this file signs or writes something else than before, so the newest release is signed again
EVERY, AT_LEAST, AGAIN = 300, 10, (15, 30, 60)   # seconds: between looks, between looks asked for, and after one that found nothing yet
MOST, KEEP_FREE = 50_000_000, 3_000_000_000
CERTS, OUT, WORK, ASKED = pathlib.Path('/certs'), pathlib.Path('/out'), pathlib.Path('/work'), pathlib.Path('/asked/look')
BASE, TOOL, ICON = pathlib.Path('/base/youtube.ipa'), pathlib.Path('/app/make_ipa.py'), pathlib.Path('/app/icon.png')
# Asked for only where the profile has it. Without the Siri one, an app that asks for Siri is stopped by the system.
WANTED = ('com.apple.developer.siri',)

PAGE = '''<!doctype html><html lang="en"><meta charset="utf-8"><meta name="viewport" content="width=device-width,initial-scale=1">
<meta name="robots" content="noindex"><meta name="referrer" content="no-referrer"><title>Install PoyoTube</title>
<style>body{margin:0;min-height:100vh;box-sizing:border-box;padding:24px;display:grid;place-content:center;justify-items:center;gap:20px;
background:#fff0f3;color:#3b1119;font:17px/1.5 -apple-system,system-ui,sans-serif;text-align:center}h1{margin:0;font-size:28px}p{margin:0;max-width:440px}
img{width:120px;height:120px;border-radius:27px}a{background:#b3152f;color:#fff;font-weight:700;font-size:20px;padding:18px 32px;border-radius:16px;text-decoration:none}
@media(prefers-color-scheme:dark){body{background:#2a1418;color:#ffe3e8}a{background:#ff8fa0;color:#2a0a10}}</style>
<img alt="" src="data:image/png;base64,PICTURE"><h1>PoyoTube VERSION</h1><a href="LINK">Install PoyoTube</a>
<p>Open this page in Safari on your iPad. Tap Install, then look for PoyoTube on the Home Screen. Installing over an older version keeps your sign-in and settings.</p></html>
'''


class Refused(Exception):
    """A reason that is safe to write in the log."""


def ends(profile):
    return f"{profile['ExpirationDate']:%Y-%m-%dT%H:%M:%SZ}"


def fetch(url, most=1_000_000):
    with urllib.request.urlopen(urllib.request.Request(url, headers={'User-Agent': 'ipa-signer'}), timeout=60) as answer:
        data = answer.read(most + 1)
    if len(data) > most:
        raise Refused('A download is larger than expected.')
    return data


def run(*command):
    done = subprocess.run([str(each) for each in command], stdout=subprocess.PIPE, stderr=subprocess.STDOUT, timeout=900)
    if done.returncode:
        raise Refused(f'{pathlib.Path(str(command[0])).name} failed: ' + ' | '.join(done.stdout.decode('utf-8', 'replace').splitlines()[-4:]))


def read_profile(data):
    profile = plistlib.loads(data[data.index(b'<?xml'):data.index(b'</plist>') + len(b'</plist>')])
    if profile['ExpirationDate'] <= datetime.datetime.now(datetime.timezone.utc).replace(tzinfo=None):
        raise Refused(f"The profile ended on {profile['ExpirationDate']:%Y-%m-%d}.")
    if not profile.get('ProvisionedDevices') or profile['Entitlements'].get('get-task-allow'):
        raise Refused('The profile isn’t an ad hoc one, which lists the iPads.')
    return profile


def entitlements(profile):
    """Only what the app needs, however much more the profile allows. The keychain group is the app's own where the profile lets it be,
    because every app signed with this profile would otherwise share one."""
    allowed = profile['Entitlements']
    prefix, own = allowed['application-identifier'].split('.', 1)
    whole, group = f'{prefix}.{BUNDLE if "*" in own else own}', f'{prefix}.{BUNDLE}'
    return {'application-identifier': whole, 'com.apple.developer.team-identifier': profile['TeamIdentifier'][0], 'get-task-allow': False,
            'keychain-access-groups': [group if {group, f'{prefix}.*'} & set(allowed.get('keychain-access-groups', [])) else whole],
            **{name: allowed[name] for name in WANTED if name in allowed}}


def digest_of(path):
    with path.open('rb') as file:
        return hashlib.file_digest(file, 'sha256').hexdigest()


def give_profile(ipa, profile):
    """zsign puts the profile into the app only. The widgets and other parts need it too, and before they are signed."""
    with zipfile.ZipFile(ipa, 'a', zipfile.ZIP_DEFLATED) as app:
        names = set(app.namelist())
        for bundle in sorted({found[0] for name in names if (found := re.match(r'.+\.appex/', name))}):
            if bundle + 'embedded.mobileprovision' in names:
                raise Refused(f'{bundle} already has a profile.')
            app.writestr(bundle + 'embedded.mobileprovision', profile)


def check(before, signed, profile, version, feed, until):
    """Nothing but signatures and names may have changed, and every part has to carry the profile."""
    with zipfile.ZipFile(before) as old, zipfile.ZipFile(signed) as new:
        if new.testzip() is not None:
            raise Refused('The signed app is damaged.')
        info, names = plistlib.loads(new.read(APP + 'Info.plist')), set(new.namelist())
        if (info['CFBundleIdentifier'], info['PoyoTubeVersion'], info['PoyoTubeFeed'], info['PoyoTubeUntil'], info['CFBundleDisplayName']) != (BUNDLE, version, feed, until, 'PoyoTube'):
            raise Refused('The signed app isn’t the one that went in.')
        bundles = {APP} | {found[0] for name in old.namelist() if (found := re.match(r'.+\.appex/', name))}
        for bundle in bundles:
            own = plistlib.loads(new.read(bundle + 'Info.plist'))['CFBundleIdentifier']
            if own != BUNDLE and not own.startswith(BUNDLE + '.'):
                raise Refused(f'{bundle} is still called {own}.')
            if bundle + 'embedded.mobileprovision' not in names or new.read(bundle + 'embedded.mobileprovision') != profile:
                raise Refused(f'{bundle} has no profile.')
            if bundle + '_CodeSignature/CodeResources' not in names:
                raise Refused(f'{bundle} has no signature.')
        if LIBRARY not in names:
            raise Refused('The tweak is missing.')
        for name in old.namelist():
            if name.endswith('/') or '/_CodeSignature/' in name or '/SC_Info/' in name or name.endswith('/embedded.mobileprovision'):
                continue
            if name not in names:
                raise Refused(f'Signing dropped {name}.')
            if not name.endswith('/Info.plist') and (data := old.read(name)) != new.read(name) and data[:4] not in (b'\xcf\xfa\xed\xfe', b'\xca\xfe\xba\xbe'):
                raise Refused(f'Signing changed {name}.')
        return info['CFBundleVersion']


def replace(path, data):
    """In one step, so that nobody is handed half a file."""
    fresh = path.with_name(path.name + '.new')
    fresh.write_bytes(data)
    os.replace(fresh, path)


def picture(ipa):
    with zipfile.ZipFile(ipa) as app:
        return base64.b64encode(app.read(APP + 'PoyoTubeIcon60x60@3x.png')).decode()


def publish(signed, version, inner, site, seal, until):
    state, folder, fresh = read_state(), OUT / version, OUT / 'new'
    shutil.rmtree(fresh, ignore_errors=True)
    fresh.mkdir()
    shutil.copyfile(signed, fresh / 'app.ipa')
    (fresh / 'app.plist').write_bytes(plistlib.dumps({'items': [{
        'assets': [{'kind': 'software-package', 'url': f'{site}/{version}/app.ipa'}],
        'metadata': {'bundle-identifier': BUNDLE, 'bundle-version': inner, 'kind': 'software', 'title': 'PoyoTube'},
    }]}))
    shutil.rmtree(folder, ignore_errors=True)
    os.replace(fresh, folder)
    manifest = f'{site}/{version}/app.plist'
    link = 'itms-services://?action=download-manifest&url=' + urllib.parse.quote(manifest, safe='')
    replace(OUT / 'index.html', PAGE.replace('VERSION', version).replace('LINK', html.escape(link)).replace('PICTURE', picture(signed)).encode())
    replace(OUT / 'current.json', json.dumps({'version': version, 'manifest': manifest, 'page': f'{site}/', 'until': until}).encode())
    replace(OUT / 'state.json', json.dumps({'version': version, 'seal': seal}).encode())
    # The one before stays for one more release, for an iPad that is just asking whether to install it.
    for old in OUT.iterdir():
        if old.is_dir() and old.name not in (version, state.get('version')):
            shutil.rmtree(old, ignore_errors=True)


def read_state():
    try:
        return json.loads((OUT / 'state.json').read_text())
    except (OSError, ValueError):
        return {}


def parts(version):
    return [int(part) for part in version.split('.')]


def sign_newest(site, base):
    try:
        version = json.loads(fetch(f'https://github.com/{REPO}/releases/latest/download/update.json'))['version']
    except urllib.error.HTTPError as error:
        if error.code == 404:   # no release yet, or GitHub is still putting it in place: no trouble, so the next look is soon
            return None
        raise
    if not isinstance(version, str) or not re.fullmatch(r'\d+\.\d+\.\d+', version):
        raise Refused('The release says nothing usable of itself.')
    p12, profile_data = (CERTS / 'Distribution.p12').read_bytes(), (CERTS / 'Distribution.mobileprovision').read_bytes()
    profile = read_profile(profile_data)
    seal = hashlib.sha256(p12 + profile_data + TOOL.read_bytes() + ICON.read_bytes() + f'{site} {base} {FORMAT}'.encode()).hexdigest()
    state = read_state()
    if state and (OUT / state['version'] / 'app.ipa').is_file():
        if parts(version) < parts(state['version']) or (version == state['version'] and seal == state['seal']):
            return None
    listed = json.loads(fetch(f'https://api.github.com/repos/{REPO}/releases/tags/v{version}'))
    digest = next((asset['digest'] for asset in listed['assets'] if asset['name'] == 'PoyoTube.deb'), None)
    if not digest:   # still being put in place
        return None
    package = fetch(f'https://github.com/{REPO}/releases/download/v{version}/PoyoTube.deb', MOST)
    if digest != 'sha256:' + hashlib.sha256(package).hexdigest():
        raise Refused('The download isn’t what the release lists.')
    return sign(package, version, site, seal, profile, profile_data)


def sign(package, version, site, seal, profile, profile_data):
    if shutil.disk_usage(WORK).free < KEEP_FREE:
        raise Refused('The disk has too little room.')
    for left in WORK.iterdir():   # from a look that was cut short
        shutil.rmtree(left, ignore_errors=True)
    feed, until = f'{site}/current.json', ends(profile)
    with tempfile.TemporaryDirectory(dir='/tmp') as secret, tempfile.TemporaryDirectory(dir=WORK) as name:
        keys, work = pathlib.Path(secret), pathlib.Path(name)
        (work / 'tweak.deb').write_bytes(package)
        (work / 'zsign').mkdir()
        # In a file, because the address is a secret and others on the machine can read command lines.
        (work / 'more').write_text(f'--info\nPoyoTubeVersion={version}\n--info\nPoyoTubeUntil={until}\n--info\nPoyoTubeFeed={feed}\n')
        run(sys.executable, TOOL, BASE, work / 'tweak.deb', work / 'in.ipa', '--icon', ICON, f"@{work / 'more'}")
        give_profile(work / 'in.ipa', profile_data)
        (work / 'entitlements.plist').write_bytes(plistlib.dumps(entitlements(profile)))
        # zsign takes a password only on its command line, where others on the machine could read it. This is in memory only.
        source = ('openssl', 'pkcs12', '-in', CERTS / 'Distribution.p12', '-passin', f"file:{CERTS / 'password.txt'}", '-legacy')
        run(*source, '-nodes', '-nocerts', '-out', keys / 'key.pem')
        run(*source, '-nokeys', '-clcerts', '-out', keys / 'cert.pem')
        try:
            run('openssl', 'x509', '-in', keys / 'cert.pem', '-noout', '-checkend', '0')
        except Refused:
            raise Refused('The certificate has ended.') from None
        run('openssl', 'x509', '-in', keys / 'cert.pem', '-outform', 'DER', '-out', keys / 'cert.der')
        # zsign signs with any certificate, but an app signed with one that isn't in the profile never installs.
        if (keys / 'cert.der').read_bytes() not in [bytes(each) for each in profile['DeveloperCertificates']]:
            raise Refused('The certificate isn’t the profile’s.')
        run('zsign', '-k', keys / 'key.pem', '-c', keys / 'cert.pem', '-m', CERTS / 'Distribution.mobileprovision',
            '-e', work / 'entitlements.plist', '-b', BUNDLE, '-z', '6', '-t', work / 'zsign', '-o', work / 'out.ipa', work / 'in.ipa')
        inner = check(work / 'in.ipa', work / 'out.ipa', profile_data, version, feed, until)
        publish(work / 'out.ipa', version, inner, site, seal, until)
    return f"signed {version}, good until {profile['ExpirationDate']:%Y-%m-%d}"


def asked_at():
    try:
        return os.stat(ASKED, follow_symlinks=False).st_mtime_ns
    except OSError:
        return None


def wait(seconds, at_least, seen):
    """Tells whether someone asked for a look before the time was over."""
    start = time.monotonic()
    while (waited := time.monotonic() - start) < seconds:
        if waited >= at_least and asked_at() != seen:
            return True
        time.sleep(min(2, seconds - waited))
    return False


def main():
    site = f"{os.environ['ORIGIN'].rstrip('/')}/{os.environ['KEY']}"
    if not re.fullmatch(r'https://[^/]+/[0-9a-f]{64}', site):
        raise SystemExit('ORIGIN has to be https and KEY 64 hex digits.')
    os.umask(0o022)
    base, said, trouble, again = digest_of(BASE), None, 0, []
    while True:
        seen = asked_at()   # read first, so that asking during a look brings another one
        line = None
        try:
            line, trouble = sign_newest(site, base), 0
        except Refused as reason:
            line, trouble = f'not signed: {reason}', trouble + 1
        except Exception as error:
            line, trouble = f'not signed: {type(error).__name__} {getattr(error, "code", "")}'.rstrip(), trouble + 1
        if line and line != said:   # the same trouble is said once
            print(f'{datetime.datetime.now(datetime.timezone.utc):%Y-%m-%dT%H:%M:%SZ} {line}')
        said = line
        if trouble:
            asked = wait(min(EVERY * 2 ** min(trouble, 4), 3600), 60, seen)
        else:
            asked = wait(again.pop(0) if again and not line else EVERY, AT_LEAST, seen)
        if asked:
            again = list(AGAIN)


if __name__ == '__main__':
    main()
