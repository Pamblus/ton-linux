# Local checks

Use Linux with Git, Bash, GNU coreutils and Python 3. Run commands from the repository root. No wallet or RPC endpoint is required.

## Inspect the saved run

```sh
bash tools/check.sh
tail -n 8 evidence/cold-uart.txt
```

Expect six matching SHA-256 digests, script syntax checks and the ordered serial milestones ending at the shell. If a digest fails, restore the tracked byte stream before investigating. Do not regenerate the manifest to silence a mismatch.

## Execute the emulator tests

Install the Acton 1.2.1 toolchain. The first run may download the matching standard library. If Acton is outside PATH, set ACTON to the absolute executable path.

```sh
acton --version
bash tools/smoke.sh
```

Expect three tests across two files. The CPU test runs two ADDI instructions, checks x0, x5, x6 and verifies that the PC advanced by eight bytes. The other tests cover RAM boundaries and register serialization. They do not execute Linux or test message delivery.

For the guest patch pipeline, read [inputs and limitations](REPRODUCE.md) before downloading anything. A different Linux image cannot substitute for the pinned input.
