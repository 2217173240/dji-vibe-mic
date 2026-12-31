"""Read-only validation of the archived materials. No third-party packages or network required."""
from pathlib import Path
import csv
import hashlib
import subprocess
import sys
import zipfile

root = Path(__file__).resolve().parent
research = root/'evidence'

def checked(folder):
    files = {}
    for line in (folder/'SHA256SUMS').read_text(encoding='utf-8').splitlines():
        digest, name = line.split('  ',1)
        path = folder/name
        if (name in files or path.resolve() != path or folder not in path.parents or
                not path.is_file() or hashlib.sha256(path.read_bytes()).hexdigest() != digest):
            raise SystemExit('Missing, duplicated or altered file: '+name)
        files[name] = path
    if not files:
        raise SystemExit('Empty checksum file.')
    return files

def read(path):
    with path.open(encoding='utf-8-sig', newline='') as f:
        return list(csv.DictReader(f))

def verify():
    inventory = checked(root)
    original = checked(research)
    print('Checked',len(inventory),'archive files and',len(original),'original research files',flush=True)
    original['SHA256SUMS'] = research/'SHA256SUMS'
    archive = root/'DJI-Mic-Evidence-20261231.zip'
    prefix = archive.stem+'/'
    with zipfile.ZipFile(archive) as bundle:
        if sorted(bundle.namelist()) != sorted(prefix+key for key in original):
            raise SystemExit('Archive entries do not match the original file list.')
        for name,file in original.items():
            if bundle.read(prefix+name) != file.read_bytes():
                raise SystemExit('ZIP content differs: '+name)
    dji = read(root/'history'/'dji-check-2.0.1.csv')
    reference = read(root.parent/'Docs'/'DJIReferences.csv')
    if (len(dji) != 62 or len(reference) != len(dji) or
            sorted((r['file'],r['pages'],r['sha256_local'],r['djicdn']) for r in dji) !=
            sorted((r['file'],r['pages'],r['sha256'],'matched') for r in reference)):
        raise SystemExit('DJI reference history mismatch.')
    print('ZIP contents matched, 62 historical documents checked against the source index',flush=True)
    subprocess.run([sys.executable,'-B',research/'replay'/'check.py'],check=True)

if __name__ == '__main__':
    verify()
