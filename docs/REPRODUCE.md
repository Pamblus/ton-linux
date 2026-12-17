# Reproduction and limits

The default checks need no guest image or network. Run `bash tools/check.sh` to validate hashes, inspect the captured serial tail, and parse the checked-in Python and Bash scripts. Run `bash tools/smoke.sh` with Acton 1.2.1 to execute an instruction-level smoke test using only synthetic machine code.

## Guest patch build (inputs not distributed here)

The recipe requires Python 3.11.2, GNU coreutils and GNU RISC-V Binutils 2.40 (the Debian 2.40-2+4+b1 build). Put the original prebuilt Linux Image and baseline 12 MiB DTB in an input directory, along with copies of the pinned `contracts/RvCore.tolk` and `contracts/types.tolk`. The inputs must match `guest/patches/INPUTS.sha256`. Use a new output directory.

```sh
bash guest/patches/build.sh ./inputs ./guest-build
```

Use `RISCV_PREFIX` to specify another path prefix for the tools, including the final hyphen. The script checks the inputs and expected outputs. The release candidate reproduced all five output hashes in a fresh directory on the research server with existing dependencies; the exact original Image has not been recreated from a publicly documented kernel/Buildroot config.

## What this checkout does not reproduce

The full 134-segment cold replay and the 16 MiB transaction series require additional guest inputs, checkpoint fixtures and harness material. The transcripts here are evidence from the completed runs, not a substitute for re-execution. Public-network cold boot, a clean-machine installation and fees for the current candidate are unverified. No guest Image, DTB, wallet or private snapshot is included.
