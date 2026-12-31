"""Recover reviewed branches in a new checkout. No network, remotes, or existing ref edits."""
from pathlib import Path
import argparse
import csv
import hashlib
import os
import subprocess

here = Path(__file__).resolve().parent
archive = here / 'history'
bundle = archive / 'changes.bundle'
base = '14c549907ac668e82ad3a6d1aa6d738f7d2569fe'
env = os.environ.copy()
for key in ('GIT_DIR','GIT_WORK_TREE','GIT_INDEX_FILE','GIT_OBJECT_DIRECTORY',
            'GIT_COMMON_DIR','GIT_ALTERNATE_OBJECT_DIRECTORIES','GIT_NAMESPACE'):
    env.pop(key, None)
env.update(GIT_NO_REPLACE_OBJECTS='1', GIT_ALLOW_PROTOCOL='file', GIT_TERMINAL_PROMPT='0')

def require(ok, message):
    if not ok:
        raise SystemExit(message)

def git(folder, *args, stdin=None):
    return subprocess.check_output(
        ['git', '-C', folder, '-c', 'core.autocrlf=false', '-c', 'fetch.fsckObjects=true', *args],
        input=stdin, text=True, env=env).strip()

def checked_file(name):
    path = here / name
    expected = dict((f,d) for d,f in (line.split('  ',1) for line in
                    (here / 'SHA256SUMS').read_text(encoding='utf8').splitlines()))
    require(path.resolve() == path and hashlib.sha256(path.read_bytes()).hexdigest() == expected[name],
            f'Digest mismatch in {name}.')

def restore(dest):
    source = here.parent
    require(not dest.exists() and not dest.is_symlink(), 'Choose a destination that does not already exist.')
    require(source != dest and source not in dest.parents, 'Use a destination outside the backup checkout.')
    require(git(source, 'rev-parse', '--is-shallow-repository') == 'false',
            'Use a full Git clone of the backup branch. A ZIP or shallow clone lacks history.')
    for name in ('history/refs.csv', 'history/changes.bundle'):
        checked_file(name)
    with (archive / 'refs.csv').open(encoding='utf8', newline='') as f:
        refs = list(csv.DictReader(f))
    wanted = {r['ref']:r['commit'] for r in refs}
    require(len(wanted) == len(refs) == 17 and wanted['refs/heads/main'] == base, 'Unexpected ref set.')
    expected = {r['ref']:r['commit'] for r in refs if r['source'] == 'changes.bundle'}
    listed = git(source, 'bundle', 'list-heads', bundle)
    require({name:key for key,name in map(str.split,listed.splitlines())} == expected, 'Unexpected bundle refs.')
    for name in wanted:
        require(name.startswith(('refs/heads/', 'refs/tags/')), 'Invalid namespace.')
        git(source, 'check-ref-format', name)
    dest.mkdir()
    git(dest, 'init', '-q', '-b', 'restore-in-progress')
    git(dest, 'fetch', '-q', '--no-tags', '--no-write-fetch-head', str(source), base)
    git(dest, 'update-ref', 'refs/heads/main', base, '')
    git(dest, 'bundle', 'verify', bundle)
    git(dest, 'bundle', 'unbundle', bundle)
    lines = []
    for r in refs:
        name, commit = r['ref'], r['commit']
        require(git(dest, 'rev-parse', '--verify', commit + '^{commit}') == commit, name)
        require(git(dest, 'rev-parse', commit + '^{tree}') == r['tree'], name)
        if name != 'refs/heads/main':
            lines.append('create ' + name + ' ' + commit + '\n')
    git(dest, 'update-ref', '--stdin', stdin=''.join(lines))
    git(dest, 'switch', '-q', 'main')
    git(dest, 'fsck', '--full', '--no-dangling', '--no-progress')
    found = git(dest, 'for-each-ref', '--format=%(objectname) %(refname)').splitlines()
    require({r:c for c,r in map(str.split,found)} == wanted, 'Ref check failed.')
    require(not git(dest, 'status', '--porcelain'), 'Unexpected changes in restored files.')
    require(not git(dest, 'remote'), 'Unexpected remote.')
    print('Restored 13 branches, 4 tags and their Git history to',dest)
    print('Clean main at',base)

if __name__ == '__main__':
    cli = argparse.ArgumentParser(description=__doc__)
    cli.add_argument('destination', type=Path)
    arg = cli.parse_args()
    require(not arg.destination.is_symlink(), 'Choose a new directory.')
    restore(arg.destination.resolve())
