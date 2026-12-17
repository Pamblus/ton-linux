#!/usr/bin/env bash
set -euo pipefail
export LC_ALL=C
unset PYTHONOPTIMIZE
export PYTHONDONTWRITEBYTECODE=1
if [[ $# != 2 ]]; then echo 'usage: bash build.sh INPUT_DIR NEW_OUTPUT_DIR' >&2; exit 2; fi
src=$(cd -- "$(dirname -- "${BASH_SOURCE[0]}")" && pwd)
inp=$(cd -- "$1" && pwd)
out=$2
prefix=${RISCV_PREFIX:-riscv64-unknown-elf-}
py=${PYTHON:-python3}
[[ "$("$py" --version)" == 'Python 3.11.2' ]] || { echo 'Expected Python 3.11.2' >&2; exit 3; }
for name in as ld objcopy; do
    version=$("${prefix}$name" --version)
    first=${version%%$'\n'*}
    [[ "$first" == *'2.40-2+4+b1) 2.40' ]] || { printf 'Unexpected %s: %s\n' "$name" "$first" >&2; exit 3; }
done
(cd "$inp"; sha256sum --strict -c "$src/INPUTS.sha256")
mkdir -- "$out"
cd -- "$out"
"$py" "$src/prepare_init.py" "$inp/Image"
"$py" "$src/prepare_remount.py"
"${prefix}as" -march=rv32ima -mabi=ilp32 -o devlinks.o "$src/devlinks.S"
"${prefix}ld" -m elf32lriscv --no-relax -Ttext=0 -o devlinks.elf devlinks.o
"${prefix}objcopy" -O binary -j .text devlinks.elf devlinks.text
"$py" "$src/prepare_devlinks.py"
"$py" "$src/prepare_dtb.py" "$inp/baseline.dtb"
sha256sum --strict -c "$src/OUTPUTS.sha256"
