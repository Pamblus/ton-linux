# Reproduction roadmap

| Milestone | Acceptance check |
|---|---|
| Guest provenance | Record upstream revisions, configurations, source notices and deterministic Image and DTB builds. Match the pinned hashes or identify a new baseline. |
| Independent CPU comparison | Publish the reference runner and compare pc, registers, CSR, RAM and serial output on the same input sequence. |
| Cold replay | Start at reset on a clean machine, chain actual storage through 134 segments and publish per-segment hashes and costs. |
| Transaction replay | Repeat through capped messages to a shell, including failures and forwarding costs. The current cold message run stops at first output. |
| Network experiment | Document a fresh Testnet deployment, code hash, transaction chain and fees before claiming public cold boot. |
