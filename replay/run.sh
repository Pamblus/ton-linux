#!/usr/bin/env bash
set -euo pipefail
unset PYTHONOPTIMIZE
root=$(cd "$(dirname "$0")/.." && pwd)
mode=${1:?choose capped or direct}
guest=$(cd "${2:?guest directory}" && pwd)
case "$mode" in
  capped) count=16; table=capped ;;
  direct) count=134; table=continuous ;;
  *) exit 2 ;;
esac
last=${3:-$count}
[[ $last =~ ^[1-9][0-9]*$ ]] && ((last<=count)) || exit 2
(cd "$guest"; grep -E '  (Image.devlinks-single|no-cpu-map.dtb)$' "$root/guest/patches/OUTPUTS.sha256" | sha256sum --strict -c -)
work=$(mktemp -d)
echo "Replay workspace: $work"
cd "$work"
mkdir continuous-replay capped-replay
cp "$root"/replay/*.py continuous-replay/
cp "$root"/replay/*.py capped-replay/
cp "$root"/replay/reference/mini-rv32ima.[ch] .
python3 - "$root/benchmarks/$table.csv" "$last" <<'PY'
import csv,sys,re,pathlib
rows=list(csv.DictReader(open(sys.argv[1])))[:int(sys.argv[2])]
marks=','.join(['0']+[r['end'] for r in rows])
p=pathlib.Path('mini-rv32ima.h')
s=re.sub(r'study_marks\[\]=\{[^}]+\}', 'study_marks[]={'+marks+'}', p.read_text())
if rows[-1]['end']!='39575113':
    s=s.replace('if(!shell)', 'if(0)')
p.write_text(s)
PY
gcc -O3 mini-rv32ima.c -lm -o rv
cd "$table-replay"
mkdir -p runner/tests
cp -r "$root/contracts" "$root/Acton.toml" runner/
timeout 120 ../rv -m 12582912 -f "$guest/Image.devlinks-single" -b "$guest/no-cpu-map.dtb" -plt 20 > "$mode.frames" 2> "$mode.ref.log"
for ((i=1;i<=last;i++)); do
    bash "$root/replay/$mode.sh" "$i" "$mode.frames" "$mode.ref.log"
    python3 - "$root/benchmarks/$table.csv" "$i" <<'PY'
import csv,sys,pathlib
i=int(sys.argv[2])
r=list(csv.DictReader(open(sys.argv[1])))[i-1]
assert pathlib.Path(f'runner/actual{i:03}/VERIFIED').read_text().split()==[r['end'],r['output_hash'],r['blocks']], 'Historical state mismatch'
fixture = pathlib.Path(f'runner/fixture{i:03}')
before = (fixture / 'uart-before.bin').read_bytes()
after = (fixture / 'uart-end.bin').read_bytes()
if len(after) > len(before):
    print("Verified UART", flush=True)
    sys.stdout.buffer.write(after[len(before):].replace(bytes([0]), b'') + bytes([10]))
PY
done
