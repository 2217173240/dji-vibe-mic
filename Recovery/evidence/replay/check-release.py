"""Compare the public v2.0.2 source archive with pinned Git blobs without extracting it."""
from pathlib import Path
import sys,subprocess,json,hashlib,tarfile,os
pin='19cae4f2bf710b5c840a35df827162d86387ea44'
repo=Path(sys.argv[1]).resolve()
folder=Path(sys.argv[2]).resolve()
base=Path(__file__).resolve().parent.parent
if not __debug__:raise RuntimeError('Run without -O')
os.environ['GIT_NO_REPLACE_OBJECTS']='1'
def git(*args):return subprocess.check_output(['git','-C',repo,*args])
assert git('rev-parse','v2.0.2^{commit}').decode().strip()==pin
expected={}
for line in (base/'release-2.0.2.sha256').read_text().splitlines():
    digest,filename=line.split()
    assert filename in ('dji-vibe-mic-2.0.2.tar.gz','update.json','dji-vibe-mic.rb')
    assert hashlib.sha256((folder/filename).read_bytes()).hexdigest()==digest
    expected[filename]=digest
assert len(expected)==3
manifest=json.loads((folder/'update.json').read_bytes())
notes=json.loads(git('show',pin+':Distribution/ReleaseNotes.json'))
assert manifest['version']==notes['version']=='2.0.2'and manifest['notes']==notes['notes']
assert manifest['driver']=='2.1.3'and not manifest['draft']and not manifest['prerelease']
assert manifest['sourceSHA256']==expected['dji-vibe-mic-2.0.2.tar.gz']
assert manifest['caskSHA256']==expected['dji-vibe-mic.rb']
cask=(folder/'dji-vibe-mic.rb').read_bytes()
assert b'version "2.0.2"' in cask and manifest['sourceSHA256'].encode()in cask
for optional in ['tap.rb','tap-current.rb']:
    if (folder/optional).is_file():
        assert (folder/optional).read_bytes()==cask
members=set()
records={}
for line in git('ls-tree','-r','-z',pin).split(b'\0'):
    if not line:continue
    info,name=line.split(b'\t',1)
    mode,kind,key=info.split()
    assert kind==b'blob' and mode in [b'100644',b'100755']
    records[name.decode()]=(key,mode==b'100755')
with tarfile.open(folder/'dji-vibe-mic-2.0.2.tar.gz','r:gz')as t:
    for x in t:
        if x.isdir():continue
        assert x.isfile()and x.name.startswith('dji-vibe-mic-2.0.2/')
        name=x.name.split('/',1)[1]
        assert name in records and name not in members
        members.add(name)
        key,executable=records[name]
        assert (x.mode&0o111!=0)==executable,name
        assert t.extractfile(x).read()==git('cat-file','blob',key),name
assert members==set(records) and len(members)==352
print('Release tag and manifest match. 3 file digests, 352 blobs and executable flags verified.')

