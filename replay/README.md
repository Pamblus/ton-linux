# Replay a local boot

Run `python3 boot.py prepare` from the project root to populate guest-build automatically. The [launcher](../boot.py) also supports `python3 boot.py tvm 2` and `python3 boot.py capped 1`. The lower-level commands below require Acton on PATH. No wallet or RPC is involved.

Use a little-endian Linux host with GCC, Python 3.11, Bash, GNU coreutils, Acton 1.2.1 and its standard library. Run from the repository root. Start small.

```sh
bash replay/run.sh capped ./guest-build 1
bash replay/run.sh direct ./guest-build 2
```

The first command runs 13 messages through step 100,000. The second runs two direct segments through 600,000. Both prefixes were retested using the pinned files on the research host. Omit the final integer for all 16 capped batches or all 134 direct segments. Only direct mode targets the shell. The complete historical direct run recorded about 32 minutes in Acton tests. Full runs write multiple GiB. Set TMPDIR to a volume with ample space. Each run prints and retains a new working directory for inspection.

## What is compared

The wrapper selects checkpoint steps from the CSV and compiles a C reference. It writes one initial RAM image and a frame per marker. Each frame has 53 little-endian 32-bit words and 12 MiB of RAM. The reference keeps CPU state in the final 192 bytes, which the generator masks in guest RAM.

Only the reset fixture initializes execution. Each subsequent Acton test reconstructs the previous result from its metadata and RAM shards, checks the hash and compares guest state and UART with the reference. The wrapper also checks the output hash against the archived row. Full replay requires the original guest, but no private checkpoint download.

## Provenance

[mini-rv32ima](https://github.com/cnlohr/mini-rv32ima) by Charles Lohr, copyright 2022, used under the MIT option in its source headers. This research variant adds frame capture, serial input and deterministic checkpoints. The packaged wrapper requires an external DTB. The upstream default DTB is omitted. See [license](../LICENSE). The exact upstream revision for this modified copy has not been established.
