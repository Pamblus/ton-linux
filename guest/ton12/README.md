# Linux 6.1.14 NOMMU · 12 MiB TON guest

Run from the root of a clone or an unpacked GitHub ZIP. Use a little-endian Linux machine with Python 3.11 or newer, GCC and normal GNU command-line tools. No RISC-V cross compiler, node, key or wallet is needed.

| Command | What executes |
|---|---|
| `python3 boot.py prepare` | Download and reconstruct the guest only |
| `python3 boot.py` | Boot the C reference to the root prompt and compare all 3,396 serial bytes with the local TVM capture |
| `python3 boot.py tvm 1` | Execute one direct TVM segment from reset, 348,237 guest instructions |
| `python3 boot.py tvm` | Request all 134 direct TVM segments to the root prompt |
| `python3 boot.py capped 1` | Execute the first 13 gas-limited messages in a local emulator |
| `python3 boot.py capped` | Request all 961 local messages to the first kernel line |

The reference boot uses fresh CPU execution. Login is scripted. It stops at the prompt and prints the captured serial stream. The TVM modes verify guest output after each segment. They need Bash, GNU coreutils and Acton 1.2.1. On glibc Linux x86-64 or ARM64 the wrapper retrieves the matching [Acton release](https://github.com/ton-blockchain/acton/releases/tag/v1.2.1) if missing from PATH and verifies its archive digest. Full runs can take tens of minutes and require several GiB in TMPDIR. The [runner](../../replay/README.md) prints its working directory and retains the checkpoints.

## Exact guest contents

This package includes our startup changes as [patch scripts](../patches/), the 576-byte compiled [device-link helper](devlinks.text) from [devlinks.S](../patches/devlinks.S) and the 1,536-byte [device tree](no-cpu-map.dtb). The 12 MiB tree derives from [CNLohr's tree](https://github.com/cnlohr/mini-rv32ima/blob/84858f58cb41899705e2ff2d6ee3b2d5c0795bfe/mini-rv32ima/sixtyfourmb.dtb) under [MIT](LICENSE.dtb). We adjusted the memory range and removed the empty CPU map.

The [base archive](https://github.com/cnlohr/mini-rv32ima-images/blob/7da8c6e486b7d510426b5c2283cd338abcf04eb7/images/linux-6.1.14-rv32nommu-cnl-1.zip) is fetched directly from upstream. Its kernel and embedded Buildroot filesystem are prebuilt. The launcher checks the ZIP and Image before applying the startup changes. It disables an empty init scan and a redundant remount, then replaces four link commands with the project helper. See [output hashes](../patches/OUTPUTS.sha256).

The result is the same 3,476,752-byte Image.devlinks-single used in the measurements. The complete Linux/BusyBox binary is generated locally rather than embedded in the repository. This reproduces the measured artifact from a pinned binary base. It does not rebuild the original kernel and BusyBox from source.

## Offline use and verification

Keep guest-build/Image.devlinks-single and guest-build/no-cpu-map.dtb after the first run. For an offline initial build, provide the original uncompressed [hash-pinned](../patches/INPUTS.sha256) kernel at inputs/Image. TVM also needs a locally available Acton toolchain and standard library. If a cache digest fails, move the affected cache aside and rerun. The launcher refuses mismatched files.
