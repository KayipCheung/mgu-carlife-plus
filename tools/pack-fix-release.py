"""Pack a GitHub Release for the audio-autoconnect fix branch.

Uses the prebuilt receiver payload (audio bridge v7 + Wi-Fi auto-connect JS)
and app/build-unit.py; needs neither zig nor the upstream App Kit.

Usage:
  python3 tools/pack-fix-release.py [--owner KayipCheung] [--tag v0.4.11-audio-autoconnect.1]
"""
import argparse
import gzip
import hashlib
import io
import json
import os
from pathlib import Path
import subprocess
import sys
import tarfile
from zipfile import ZipFile, ZipInfo

ROOT = Path(__file__).resolve().parents[1]
VERSION = json.loads((ROOT / 'app/package.json').read_text(encoding='utf-8'))['version']
APP = 'jackiez_carlife_review'
RECEIVER = 'jackiez-carlife-receiver'
DEFAULT_TAG = 'v' + VERSION + '-audio-autoconnect.1'


def sha(data):
    return hashlib.sha256(data).hexdigest()


def encode(obj):
    return (json.dumps(obj, ensure_ascii=False, indent=2) + '\n').encode('utf-8')


def text_bytes(data):
    return data.replace(b'\r\n', b'\n')


def pack(files):
    out = io.BytesIO()
    with gzip.GzipFile(fileobj=out, mode='wb', mtime=0) as gz:
        with tarfile.open(fileobj=gz, mode='w', format=tarfile.USTAR_FORMAT) as archive:
            for name, data in sorted(files.items()):
                if name.endswith(('.js', '.py', '.json', '.md')) or name == 'LICENSE':
                    data = text_bytes(data)
                info = tarfile.TarInfo(name)
                info.size = len(data)
                info.mode = 0o644
                archive.addfile(info, io.BytesIO(data))
    return out.getvalue()


def verify_payload():
    root = ROOT / 'receiver/prebuilt'
    component = json.loads((root / 'component.json').read_text(encoding='utf-8'))
    assert component['version'] == VERSION, 'component.json version differs'
    manifest = json.loads((root / 'payload-manifest.json').read_text(encoding='utf-8'))
    for name, digest in manifest.items():
        actual = sha((root / 'payload' / name).read_bytes())
        assert actual == digest, 'payload-manifest.json: ' + name
    for item in component['files']:
        actual = sha((root / item['path']).read_bytes())
        assert actual == item['sha256'], 'component.json: ' + item['path']
    return root


def build_app_tgz(out):
    env = {**os.environ, 'MGU_OUT': str(out)}
    subprocess.run([sys.executable, str(ROOT / 'app/build-unit.py'), APP, VERSION],
                   cwd=ROOT, env=env, check=True)
    f = out / (APP + '@' + VERSION + '.tgz')
    assert f.is_file(), 'app tgz was not produced'
    return f


def build_receiver_tgz(out, root):
    files = {}
    for p in sorted(root.rglob('*')):
        if p.is_file() and p.name != 'component.json':
            files['files/' + p.relative_to(root).as_posix()] = p.read_bytes()
    files['component.json'] = (root / 'component.json').read_bytes()
    f = out / (RECEIVER + '@' + VERSION + '.tgz')
    f.write_bytes(pack(files))
    return f


def catalog(owner, repo, tag, app_file, receiver_file, icon):
    base = 'https://github.com/{}/{}/releases/download/{}/'.format(owner, repo, tag)
    cat = json.loads((ROOT / 'catalog.json').read_text(encoding='utf-8'))
    for entry in cat['components']:
        f = app_file if entry['id'] == APP else receiver_file
        entry['artifact'] = {'name': f.name, 'size': f.stat().st_size,
                             'sha256': sha(f.read_bytes()), 'url': base + f.name}
    return cat


def guess_owner():
    env = os.environ.get('GITHUB_REPOSITORY_OWNER') or os.environ.get('GITHUB_REPOSITORY', '').split('/')[0]
    if env:
        return env
    try:
        url = subprocess.run(['git', 'remote', 'get-url', 'origin'], cwd=ROOT,
                             capture_output=True, text=True, check=True).stdout.strip()
        if url.startswith('git@github.com:'):
            return url.split(':', 1)[1].split('/')[0]
        if 'github.com/' in url:
            return url.split('github.com/', 1)[1].split('/')[0]
    except (subprocess.CalledProcessError, FileNotFoundError):
        pass
    return 'KayipCheung'


def main():
    ap = argparse.ArgumentParser()
    ap.add_argument('--owner', default=guess_owner())
    ap.add_argument('--repo', default='mgu-carlife-plus')
    ap.add_argument('--tag', default=DEFAULT_TAG)
    ap.add_argument('--out', type=Path, default=ROOT / 'dist')
    ap.add_argument('--no-root-catalog', action='store_true',
                    help='do not rewrite the repository-root catalog.json')
    args = ap.parse_args()
    out = args.out
    out.mkdir(parents=True, exist_ok=True)

    root = verify_payload()
    app_file = build_app_tgz(out)
    receiver_file = build_receiver_tgz(out, root)
    icon = (ROOT / 'app/src/carlife_review.png').read_bytes()
    (out / 'carlife.png').write_bytes(icon)

    cat = catalog(args.owner, args.repo, args.tag, app_file, receiver_file, icon)
    (out / 'catalog.json').write_bytes(encode(cat))
    if not args.no_root_catalog:
        (ROOT / 'catalog.json').write_bytes(encode(cat))

    offline = json.loads(json.dumps(cat))
    for entry in offline['components']:
        entry['artifact']['url'] = entry['artifact']['name']
    usb = out / ('mgu-carlife-plus-' + args.tag + '-usb.zip')
    with ZipFile(usb, 'w') as archive:
        for name, data in [('catalog.json', encode(offline)), ('carlife.png', icon),
                           (app_file.name, app_file.read_bytes()),
                           (receiver_file.name, receiver_file.read_bytes())]:
            archive.writestr(ZipInfo('mgu-repo/mgu-carlife-plus/' + name,
                                    date_time=(2026, 12, 26, 0, 0, 0)), data)

    sums = [app_file, receiver_file, usb, out / 'catalog.json']
    (out / 'SHA256SUMS').write_text(
        ''.join(sha(f.read_bytes()) + '  ' + f.name + '\n' for f in sums), encoding='utf-8')
    print(json.dumps({'version': VERSION, 'tag': args.tag, 'owner': args.owner,
                      'repo': args.repo, 'artifacts': [f.name for f in sums],
                      'catalog_urls': [e['artifact']['url'] for e in cat['components']],
                      'root_catalog_updated': not args.no_root_catalog},
                     ensure_ascii=False, indent=2))


if __name__ == '__main__':
    main()
