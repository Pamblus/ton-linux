# Reading the evidence

| Artifact | What it records |
|---|---|
| [cold-uart.bin](cold-uart.bin) | 3,396 raw serial bytes from local direct TVM, reset to prompt |
| [cold-uart.txt](cold-uart.txt) | Readable rendering with control bytes and trailing spaces removed |
| [warm16-uart.bin](warm16-uart.bin) | 23 bytes from a separate 16 MiB restore, including echo READY and its response |

Run `python3 tools/transcript.py` to compare the preview with the capture. The [manifest](../SHA256SUMS) pins the raw bytes and four Tolk source files. A checksum establishes consistency with the checkout. It cannot prove the origin of a capture or replay the CPU.

## Earlier Testnet demonstration

[Account](https://testnet.tonviewer.com/kQDQc_Vyaf8sDrNTMUGzdRLwlcviwx46cA5DHL9-kzFMk0Mw) · [First transaction](https://testnet.tonviewer.com/transaction/a58522dee06895d7b60f8fd2e21c1befef1d136206724daa3c1bf4c848e6b4e1)

Historical checkpoint notes record steps 46,759,865 → 46,890,194 (130,329 instructions) and serial bytes `echo TON\r\nTON\r\n~ # `. Inspect subsequent messages on the account when reviewing the sequence. The first transaction alone does not establish the final state. The account used an earlier snapshot and does not attest to the current source revision.
