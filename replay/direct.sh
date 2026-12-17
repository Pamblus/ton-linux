set -eu
i=$1; frames=$2; ref=$3
tag=$(printf '%03d' "$i")
if [ "$i" -gt 1 ]; then prior=$(printf '%03d' "$((i-1))"); test -s "runner/actual$prior/VERIFIED"; fi
python3 -B gen_replay.py "$frames" "$ref" "$i"
(cd runner; nice -n 12 timeout 300 acton test "tests/replay$tag.test.tolk" --verbose) >"replay-$tag.log" 2>&1 || { tail -40 "replay-$tag.log"; exit 12; }
grep -E 'REPLAY_|1 passed' "replay-$tag.log"
python3 - "$i" "$tag" <<'PY'
from pathlib import Path
import re,sys
i,tag=int(sys.argv[1]),sys.argv[2]
folder=Path('runner','actual'+tag)
t=Path(f'replay-{tag}.log').read_text()
assert '✓ 1 passed in 1 file' in t
out=re.search(r'REPLAY_OUT (\d+) (\d+) (\d+)',t)
assert out and int(out[3])==len(list(folder.glob('ram-*.boc'))) and (folder/'meta.boc').stat().st_size>0
if i>1:
 m=re.search(r'REPLAY_IN (\d+) (\d+) (\d+)',t)
 v=Path('runner',f'actual{i-1:03d}','VERIFIED').read_text().strip()
 assert ' '.join(m.groups())==v
(folder/'VERIFIED').write_text(' '.join(out.groups())+'\n')
PY
