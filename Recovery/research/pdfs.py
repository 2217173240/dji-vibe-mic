"""Verify local public references, or explicitly rebuild them from the original HTTPS URLs."""
import argparse
import csv
import hashlib
import os
from pathlib import Path
import re
import shutil
import subprocess
import sys
import tempfile
from collections import defaultdict
from concurrent.futures import ThreadPoolExecutor
from urllib.parse import urlsplit

here = Path(__file__).resolve().parent
catalog = here.parent/'evidence'/'pdf-index.csv'
index_page = here/'硬件图纸与PDF原文.html'

def digest(path):
    h = hashlib.sha256()
    with path.open('rb') as f:
        for b in iter(lambda: f.read(1024*1024), b''):
            h.update(b)
    return h.hexdigest()

def load():
    groups = defaultdict(list)
    actual = {}
    with catalog.open(encoding='utf-8-sig', newline='') as f:
        for r in csv.DictReader(f):
            key, sha, url = (r[k] for k in ('key', 'sha256', 'url'))
            name = key if key.endswith('.pdf') else key+'.pdf'
            uri = urlsplit(url)
            if (not re.fullmatch(r'[a-zA-Z0-9][a-zA-Z0-9._+-]*\.pdf', name)
                    or not re.fullmatch('[0-9a-f]{64}', sha)
                    or uri.scheme != 'https' or not uri.hostname or uri.username or uri.password
                    or 'public-pdf/'+name in actual):
                raise ValueError('Invalid record for '+key)
            actual['public-pdf/'+name] = sha
            groups[sha].append((name, int(r['bytes']), url))
    lines = (here/'PDF-SHA256SUMS').read_text(encoding='utf-8').splitlines()
    if (len(groups) != 233 or len(actual) != len(lines) or len(lines) != 238 or
        {s[66:]:s[:64] for s in lines} != actual):
        raise ValueError('Index differs from PDF-SHA256SUMS')
    return groups

def matches(file, size, sha):
    return (file.is_file() and not file.is_symlink()
            and file.stat().st_size == size and digest(file) == sha)

def add_new(file, data):
    # Only link complete, verified files. No pre-existing path is removed.
    if file.is_symlink():
        raise ValueError('Refusing symbolic link at '+str(file))
    try:
        os.link(data,file)
    except FileExistsError:
        pass
    except OSError:
        with data.open('rb') as src, file.open('xb') as dst:
            shutil.copyfileobj(src,dst)

def recover(item):
    sha, entries = item
    try:
        valid = None
        for name,size,url in entries:
            file = dest/name
            if file.is_symlink() or file.exists():
                if not matches(file,size,sha):
                    return f'Existing file differs, left untouched: {name}'
                valid = file
        if not args.fetch:
            if not all((dest/n).is_file() for n,_,_ in entries):
                return f'Missing: {entries[0][0]}'
            return None
        with tempfile.TemporaryDirectory(dir=dest) as temp:
            data = Path(temp)/'source.pdf'
            if valid is None:
                for name,size,url in entries:
                    p = subprocess.run(['curl','-q','-fsSL','--globoff','--compressed',
                        '--proto','=https','--proto-redir','=https','--connect-timeout','12',
                        '--max-time','90','--max-filesize',str(max(size+65536,size*2)),
                        '--retry','1','--output',str(data),'--',url], capture_output=True)
                    if p.returncode == 0 and matches(data,size,sha):
                        valid = data
                        break
            if valid is None:
                return 'Unavailable or changed, skipped: '+entries[0][0]
            for name,size,url in entries:
                path = dest/name
                add_new(path,valid)
                if not matches(path,size,sha):
                    return 'Verification failed: '+name
    except OSError as exc:
        return entries[0][0]+': '+str(exc)
    return None

if __name__ == '__main__':
    p = argparse.ArgumentParser(description=__doc__)
    p.add_argument('folder', type=Path, help='The local library folder containing public-pdf/')
    p.add_argument('--fetch', action='store_true', help='Download missing originals and copy reader')
    p.add_argument('--jobs', type=int, choices=range(1,5), default=3)
    args = p.parse_args()
    groups = load()
    target = args.folder.resolve()
    dest = target/'public-pdf'
    if dest.is_symlink():
        raise SystemExit('Refusing a symbolic link for public-pdf')
    if args.fetch:
        if not shutil.which('curl'):
            raise SystemExit('curl is required for --fetch')
        dest.mkdir(parents=True, exist_ok=True)
        for item in (index_page,here/'PDF-SHA256SUMS'):
            file = target/item.name
            if not file.exists():
                with item.open('rb') as src, file.open('xb') as dst:
                    shutil.copyfileobj(src,dst)
            if not matches(file,item.stat().st_size,digest(item)):
                raise SystemExit('Existing reader or index differs. Choose a new folder.')
    elif not dest.is_dir():
        raise SystemExit('No public-pdf/ folder. Supply --fetch to request original documents.')
    errors = []
    with ThreadPoolExecutor(args.jobs) as pool:
        for count,error in enumerate(pool.map(recover,groups.items()),1):
            if error:
                errors.append(error)
                print(error, file=sys.stderr, flush=True)
            if count % 30 == 0:
                print('Checked',count,'of',len(groups),'digests',flush=True)
    if errors:
        raise SystemExit(f'{len(errors)} unmatched digests. Check the original links in pdf-index.csv.')
    print('Verified 238 local PDFs against 233 unique SHA-256 digests.')
