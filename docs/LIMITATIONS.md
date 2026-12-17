# Compatibility and limits

[Technical index](SPEC.md) · [Security](../SECURITY.md) · [Next milestones](../ROADMAP.md)

| Question | Current boundary |
|---|---|
| Can an arbitrary Linux distribution boot? | The demonstrated target is a particular RV32 NOMMU Linux image and DTB. Standard desktop images target other hardware. |
| Is the machine always running? | Execution advances during calls. State persists between them. |
| Is there a disk? | Files persist within one boot. No independently persistent block disk is demonstrated. |
| Does it have Internet access? | No interface was observed in the reference session. Socket compatibility was not established. |
| Can anyone send shell input? | The owner controls input. The public Testnet example is historical. |
| Can I rebuild everything from a clone? | Lightweight checks work without an image. boot.py fetches a pinned prebuilt base, applies the project changes and verifies the result. A kernel build from original source remains separate. The 16 MiB runner and snapshot are separate. |
| Will 134 transactions boot Linux? | 134 counts direct local segments. A separate capped experiment needed 961 messages just to reach the first line. |
| How much does Mainnet boot cost? | No full Mainnet boot measurement is available. The [Testnet record](../evidence/testnet.csv) covers a snapshot and one command. |

## Selected exits

| Exit | Check before continuing |
|---:|---|
| 110 | Sender authorization |
| 113 / 114 | Access width, alignment or unmapped device |
| 115 / 116 / 117 | Opcode, next PC alignment or CSR access |
| 142 | Seal operation and RAM hash |
| 151 / 152 | Pending input, alignment and references in the new input cell |
| 153 | UART buffer reached 4,096 bytes |
| 154 / 156 | Input readiness or expected step counter |
| 157 | Chain limit and incoming value |
| 164 | Run budget must be positive |

See [protocol](PROTOCOL.md) for exact preconditions. A TVM exit code is distinct from a guest process exit status.
