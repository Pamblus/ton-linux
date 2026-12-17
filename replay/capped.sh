set -eu
i=$1
tag=$(printf '%03d' "$i")
if [ "$i" -gt 1 ]; then older=$(printf '%03d' "$((i-1))"); test -s "runner/actual$older/VERIFIED"; fi
python3 -B gen_capped_replay.py capped.frames capped.ref.log "$i"
(cd runner; nice -n 12 timeout 300 acton test "tests/replay$tag.test.tolk" --verbose) >"capped-$tag.log" 2>&1 || { tail -44 "capped-$tag.log"; exit 12; }
grep -E 'CAPPED_TOTAL|CAPPED_SLACK|CAPPED_SIM_FEES|REPLAY_IN|REPLAY_EXEC|REPLAY_OUT|RAMDIFF|1 passed' "capped-$tag.log"
python3 - "$i" "$tag" <<'PY'
from pathlib import Path
import re,sys
i,tag=int(sys.argv[1]),sys.argv[2]
d=Path('runner','actual'+tag)
s=Path(f'capped-{tag}.log').read_text()
assert '✓ 1 passed in 1 file' in s
r=re.search(r'REPLAY_OUT (\d+) (\d+) (\d+)',s).groups()
assert len(list(d.glob('ram-*.boc')))==int(r[2]) and (d/'meta.boc').stat().st_size>0
if i>1:
 p=Path('runner',f'actual{i-1:03d}','VERIFIED').read_text().strip()
 assert ' '.join(re.search(r'REPLAY_IN (\d+) (\d+) (\d+)',s).groups())==p
(d/'VERIFIED.tmp').write_text(' '.join(r)+'\n')
(d/'VERIFIED.tmp').replace(d/'VERIFIED')
PY
