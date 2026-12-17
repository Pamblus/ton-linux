# Reproduction and limits

The default checks need no guest image or network. Run `bash tools/check.sh` to validate hashes, inspect the captured serial tail, and parse the checked-in Python and Bash scripts. Run `bash tools/smoke.sh` with Acton 1.2.1 to execute an instruction-level smoke test using only synthetic machine code.

## Standard path

Run `python3 boot.py prepare` to reconstruct the measured Linux image and DTB from a hash-pinned upstream download plus the [project files](../guest/ton12/README.md). Use `python3 boot.py` for the reference boot or `python3 boot.py tvm 1` to execute the first direct TVM segment.

## Optional developer rebuild of the helper and DTB

The recipe requires Python 3.11.2, GNU coreutils and GNU RISC-V Binutils 2.40 (the Debian 2.40-2+4+b1 build). Put the original prebuilt Linux Image and baseline 12 MiB DTB in an input directory, along with copies of the pinned `contracts/RvCore.tolk` and `contracts/types.tolk`. The inputs must match `guest/patches/INPUTS.sha256`. Use a new output directory.

```sh
bash guest/patches/build.sh ./inputs ./guest-build
```

Use `RISCV_PREFIX` to specify another path prefix for the tools, including the final hyphen. The script checks the inputs and expected outputs. The release candidate reproduced all five output hashes in a fresh directory on the research server with existing dependencies; the exact original Image has not been recreated from a publicly documented kernel/Buildroot config.

## Replay from pinned outputs

Use the [local harness](../replay/README.md) with Image.devlinks-single and no-cpu-map.dtb. The reference generates checkpoints on demand. The original guest inputs are external. The separate 16 MiB restore still requires its own runner and snapshot. Public cold boot, clean-machine reconstruction of the original kernel and live fees remain unverified.
