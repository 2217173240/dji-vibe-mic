"""Verify both released manifests and, when supplied, the original upstream source tarballs."""
import csv
import hashlib
import json
import os
from pathlib import Path
import subprocess
import sys
import tarfile

base = Path(__file__).resolve().parent
repo = Path(sys.argv[1]).resolve()
if not __debug__:
    raise SystemExit('Run without -O')
os.environ['GIT_NO_REPLACE_OBJECTS'] = '1'

def git(*args):
    return subprocess.check_output(['git','-C',repo,*args])

def sha256(path):
    return hashlib.sha256(path.read_bytes()).hexdigest()

def check(version, ref, file=None):
    pin = ref['commit']
    assert git('rev-parse', pin+'^{tree}').decode().strip() == ref['tree']
    folder = base/'release'/version
    package = f'dji-vibe-mic-{version}'
    tarname = package+'.tar.gz'
    names = (folder/'SHA256SUMS').read_text().splitlines()
    expected = {name:sha for sha,name in (line.split() for line in names)}
    assert set(expected) == {tarname,'dji-vibe-mic.rb','update.json'}
    for name in ('dji-vibe-mic.rb','update.json'):
        assert sha256(folder/name) == expected[name]
    update = json.loads((folder/'update.json').read_bytes())
    notes = json.loads(git('show',pin+':Distribution/ReleaseNotes.json'))
    cask = (folder/'dji-vibe-mic.rb').read_bytes()
    assert notes['version'] == update['version'] == version
    assert notes['notes'] == update['notes']
    assert not update['prerelease'] and not update['draft'] and update['driver']=='2.1.3'
    assert update['sourceSHA256'] == expected[tarname] and update['caskSHA256'] == expected['dji-vibe-mic.rb']
    assert f'version "{version}"'.encode() in cask and expected[tarname].encode() in cask
    print(version,'Git tree, release manifest and cask matched')
    if file is None:
        return
    assert sha256(file) == expected[tarname], file
    records = {}
    for line in git('ls-tree','-rz',pin).split(b'\0'):
        if not line:
            continue
        header,path = line.split(b'\t',1)
        mode,kind,key = header.split()
        assert kind == b'blob' and mode in (b'100644',b'100755')
        records[path.decode()] = key,mode==b'100755'
    assert len(records)==352
    with tarfile.open(file,'r:gz') as archive:
        for item in archive:
            if item.isdir():
                continue
            assert item.isfile() and item.name.startswith(package+'/')
            key,executable = records.pop(item.name.split('/',1)[1])
            assert bool(item.mode & 0o111) == executable
            assert archive.extractfile(item).read() == git('cat-file','blob',key)
    assert not records
    print(version,'Source digest, 352 files and executable flags matched')

with (base/'refs.csv').open(encoding='utf8',newline='') as f:
    refs = {row['ref']:row for row in csv.DictReader(f)}
if len(sys.argv) not in (2,4):
    raise SystemExit('Usage: check_release.py CHECKOUT [SOURCE-2.0.2.tar.gz SOURCE-2.0.3.tar.gz]')
for i, version in enumerate(('2.0.2','2.0.3')):
    check(version, refs['refs/tags/v'+version], Path(sys.argv[i+2]) if len(sys.argv)==4 else None)
