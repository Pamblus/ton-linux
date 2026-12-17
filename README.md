# Linux on TON

[Русский](README.ru.md) · [Quick start](docs/QUICKSTART.md) · [TON message reference](docs/PROTOCOL.md) · [Measurements](docs/EXPERIMENTS.md)

**A Tolk contract emulates a 32-bit RISC-V machine.** Linux 6.1.14 boots on that machine and starts a BusyBox shell. The contract stores the program counter, registers, RAM and serial device in TVM cells so another call can resume execution.

**Research preview** · The full boot ran in a local TON Virtual Machine. The public Testnet example resumed a saved system. This checkout runs a small instruction test and verifies recorded output. It cannot yet rebuild and boot the full guest independently.

## What reached the console?

Selected lines from the [12 MiB serial capture](evidence/cold-uart.txt), with timestamps omitted.

```console
Run /init as init process
Welcome to Buildroot
buildroot login: root
Jan  1 00:00:02 login[23]: root login on 'console'
~ #
```

| Starting state | Execution environment | Observed result |
|---|---|---|
| CPU reset, 12 MiB | Local direct TVM | Root prompt after 39,575,113 instructions in 134 segments |
| CPU reset, 12 MiB | Local gas-limited messages | First kernel output after 961 Run messages |
| Saved system, 16 MiB | Local gas-limited messages | 197 fragments loaded, then `echo READY` completed in 899 Run calls |
| Earlier saved system | TON Testnet | [First transaction of the echo TON demonstration](https://testnet.tonviewer.com/transaction/a58522dee06895d7b60f8fd2e21c1befef1d136206724daa3c1bf4c848e6b4e1) |

## Start here

```sh
git clone https://github.com/Pamblus/ton-linux.git
cd ton-linux
bash tools/check.sh       # Bash, Python 3, GNU coreutils
bash tools/smoke.sh       # also requires Acton 1.2.1
```

[Setup and expected output](docs/QUICKSTART.md) · [Guest inputs and replay limits](docs/REPRODUCE.md)

## Inspect or replay the measurements

- [Verify 134 direct segments and 961 local messages](benchmarks/README.md) with `python3 benchmarks/verify.py`. No guest files are needed.
- [Build the reference CPU and replay TVM checkpoints](replay/README.md) using the pinned kernel image and device tree.
- [Browse guest programs](examples/README.md), including Tiny BASIC, gzip and a synthetic FSK decoder.

## How execution resumes

```mermaid
flowchart TD
    A[Owner sends Run] --> B[Load Storage]
    B --> C[Execute RV32 instructions in TVM]
    C --> D[Update RAM and devices]
    D --> E[Save Storage]
    E --> F{Waiting for input?}
    F -->|No| A
    F -->|Yes| G[Owner sends Keys]
    G --> A
```

This shows manual stepping. [Start and Continue](docs/PROTOCOL.md) can chain bounded calls.

| For readers interested in | Entry point |
|---|---|
| CPU, guest boot and devices | [Architecture](docs/ARCHITECTURE.md) · [Core](contracts/RvCore.tolk) |
| State layout and sparse RAM | [Memory walkthrough](docs/MEMORY.md) · [Types](contracts/types.tolk) |
| Gas and optimizations | [Experiment log](docs/EXPERIMENTS.md) · [Gas accounting](docs/GAS.md) |
| Independent checks | [Evidence](evidence/README.md) · [Tests](tests/) · [Guest patches](guest/patches/) |
| Alternative loader | [16 MiB experiment](experiments/warm16/README.md) |
| Project status | [Roadmap](ROADMAP.md) · [Changes](CHANGELOG.md) · [Contributing](CONTRIBUTING.md) · [Security](SECURITY.md) |

[MIT license](LICENSE) for original project code. Linux, Buildroot and BusyBox are separate upstream projects. No guest image or saved machine state is distributed here.
