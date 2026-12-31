"""Recreate eight source tables from restored reports, archived spec values and labelled transcriptions."""
from pathlib import Path
import csv
import hashlib
import os
import re
import shutil
import subprocess
import sys
import tempfile

if not __debug__:
    raise SystemExit('Run without -O.')
here = Path(__file__).resolve().parent
exported = here.parent / 'evidence'
lib = Path(sys.argv[1]).resolve() / 'public-pdf'
sources = here/'derive'
if not shutil.which('pdftotext'):
    raise SystemExit('Install Poppler pdftotext first.')
os.environ.pop('PYTHONOPTIMIZE',None)
subprocess.run([sys.executable,'-B',here/'pdfs.py',lib.parent],check=True)
texts = '\n'.join(p.read_text(encoding='utf8') for p in sources.glob('*.py'))
ids = set(re.findall(r'(?<!\d)(\d{7})(?!\d)', texts))
firmware = {'dji-14', 'dji-29', 'dji-51', 'dji-07', 'extra-02', 'extra-07', 'extra-19'}
with tempfile.TemporaryDirectory() as tmp:
    cwd = Path(tmp)/'input'
    result = Path(tmp)/'evidence'
    for folder in (cwd/'txt',cwd/'web',result/'data'):
        folder.mkdir(parents=True)
    shutil.copyfile(exported/'pdf-index.csv',result/'pdf-index.csv')
    shutil.copyfile(here/'specifications.csv',result/'specifications.csv')
    with (result/'pdf-index.csv').open(encoding='utf-8-sig',newline='') as f:
        for r in csv.DictReader(f):
            key = r['key']
            name = Path(key).stem
            if name not in firmware and name[-7:] not in ids:
                continue
            assert Path(key).name == key and key.endswith('.pdf')
            target = cwd/'web'/key
            shutil.copyfile(lib/key,target)
            assert hashlib.sha256(target.read_bytes()).hexdigest()==r['sha256']
            subprocess.run(['pdftotext','-layout',target,cwd/'txt'/(name+'.txt')],check=True)
    for name in ['antenna','mic3antenna','bw','diagrams','zh']:
        subprocess.run([sys.executable,'-B',sources/(name+'.py')],cwd=cwd,check=True)
    expected = {'antenna','antenna-mic3','conducted','bandwidth','sar','firmware','drawings','specs-zh'}
    produced = sorted((result/'data').glob('*.csv'))
    assert {p.stem for p in produced} == expected
    for path in produced:
        if path.read_bytes() != (exported/'data'/path.name).read_bytes():
            raise SystemExit('Table differs: '+path.name)
    print('Byte-identical hardware tables:',len(produced))
