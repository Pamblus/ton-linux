![Linux on TON — RISC-V, Tolk, TVM](assets/linux-on-ton.png)

**[Testnet contract](https://testnet.tonviewer.com/kQDQc_Vyaf8sDrNTMUGzdRLwlcviwx46cA5DHL9-kzFMk0Mw)** · [Source code](contracts/RvCore.tolk)

`echo TON` · [First transaction](https://testnet.tonviewer.com/transaction/b61ca34b9aa325938c9fb0288e5f3dac0df08318059dd649dbcb84b6bef4681a) · [Last transaction](https://testnet.tonviewer.com/transaction/a58522dee06895d7b60f8fd2e21c1befef1d136206724daa3c1bf4c848e6b4e1)

[Русская версия](README.ru.md) · [Quick start](docs/QUICKSTART.md) · [Measurements](benchmarks/README.md) · [Roadmap](ROADMAP.md)

**Linux on TON is a RISC-V computer implemented as a TON smart contract.** The contract, written in Tolk, executes the machine instructions of a Linux kernel and its user programs inside the TON Virtual Machine (TVM). A serial console connects the guest to the outside world.

A transaction can only do a limited amount of work. The contract saves the program counter, registers, modified memory and device state in TON cells. The next message resumes the same machine. Even a short shell command can span hundreds of transactions.

**What runs today?** Local TVM reached an interactive root shell starting at CPU reset. On TON Testnet, an earlier contract restored an already booted machine and ran `echo TON`. A full cold boot on the public network remains an open milestone.

### Boot Linux in one command

From the downloaded project directory on Linux with Python 3 and GCC, run

```sh
python3 boot.py
```

The reference RISC-V CPU boots Linux to the root prompt and compares serial output with TVM. For **local TVM execution**, use `python3 boot.py tvm 1` for the first kernel line or `python3 boot.py tvm` for the full shell boot. Login is automated and the demo exits at the prompt. [Guest package](guest/ton12/README.md).

![Linux 6.1.14 boots to a root shell in local TVM](assets/ton-linux-boot.gif)

*Accelerated replay of the [UART capture](evidence/cold-uart.txt) from local TVM, from kernel startup to the root prompt.*

## Which Linux runs here?

| Component | Configuration |
|---|---|
| Kernel | Linux 6.1.14 NOMMU — built for a CPU without a memory management unit |
| Processor | One 32-bit RISC-V core, RV32IMA target (integer, multiply/divide, atomics) |
| Guest RAM | 12 MiB for cold boot, 16 MiB in a separate restore experiment |
| Boot memory report | 8,588 KiB available at early kernel initialization, before freeing init memory |
| User space | Buildroot · BusyBox 1.36.0 · 168 applets counted in the reference guest |
| Console | UART 8250 · `ttyS0` · `0x10000000` · 4,096-byte output buffer |
| Timer | Emulated CLINT clock and timer interrupts |
| Contract toolchain | Tolk · Acton 1.2.1 |

The [boot log](evidence/cold-uart.txt) shows Linux starting /init, Buildroot accepting a root login and BusyBox presenting a prompt. The harness supplies the login only after the prompt appears.

```console
[    1.233101] Run /init as init process
Welcome to Buildroot
buildroot login: root
Jan  1 00:00:02 login[23]: root login on 'console'
~ #
```

In a separate [reference session](examples/busybox/console.txt), the shell ran loops, pipes, file operations and background processes. Files survived across commands in the same boot. A fresh reset starts with the original image. The test found no network interface. Guest root does not control the TON account.

### Inside the 12 MiB machine

| Parameter | 12 MiB contract |
|---|---|
| Registers | 32 × 32 bits, x0 fixed at zero |
| Instruction / step counter | 32 / 64 bits |
| RAM addresses | `0x80000000`–`0x80BFFFFF` |
| Storage layout | 120 bytes per page, 425 pages per block |
| RAM blocks at the shell | 181 / 247 |
| Timer sampling | Every 1,024 guest instructions, phase adjusted |
| Output limit | 4 096 bytes per input buffer |

[Full specification and developer reference](docs/SPEC.md) · [Instruction coverage](docs/ISA.md) · [Boot milestones](docs/BOOT.md) · [Compatibility and limits](docs/LIMITATIONS.md)

## How much does it cost?

**Local tests cost zero GRAM.** They run on your computer without a wallet or deployment. The table below reports the historical net spend of one [Testnet contract](https://testnet.tonviewer.com/kQDQc_Vyaf8sDrNTMUGzdRLwlcviwx46cA5DHL9-kzFMk0Mw) using a saved shell.

| Testnet operation | Contract transactions | Compute gas | Elapsed | Test GRAM spent |
|---|---:|---:|---:|---:|
| Deploy, load 182 RAM blocks and seal | 184 | 1 320 685 | 13 min 57 s | 7.518693274 |
| Run `echo TON` | 838 | 740 755 786 | 3 min 43 s | 49.449939971 |
| **Total** | **1 022** | **742 076 471** | Two intervals | **56.968633245** |

The command ran 130,329 guest instructions across 17 batches. The spend accounts for refunds and changes to the contract balance. It includes more than compute fees. Storage can continue to accrue after execution stops. Different commands take different paths, so the example is neither a flat command price nor a Mainnet estimate.

[First command transaction](https://testnet.tonviewer.com/transaction/b61ca34b9aa325938c9fb0288e5f3dac0df08318059dd649dbcb84b6bef4681a) · [Last command transaction](https://testnet.tonviewer.com/transaction/a58522dee06895d7b60f8fd2e21c1befef1d136206724daa3c1bf4c848e6b4e1) · [Testnet records](evidence/testnet.csv)

### How much work does a cold boot take?

| Local TVM experiment | Guest instructions | Execution | Compute gas |
|---|---:|---|---:|
| Reset → first kernel line | 348 237 | 961 capped messages | 839 834 481 |
| Reset → root prompt | 39 575 113 | 134 direct segments | 146 070 822 008 |
| Restored 16 MiB guest → `echo READY` | 142 139 | 899 Run | 803 497 182 |

The first row covers only the beginning of the second run, using a different execution mode. Direct segments can exceed the gas limit of a network transaction. The 16 MiB row excludes loading the snapshot and sending the input. [Gas accounting](docs/GAS.md) explains the boundaries.

## Try it locally

Use Linux with Git, Bash, GNU coreutils and Python 3. No guest image is needed for these checks.

```sh
git clone https://github.com/Pamblus/ton-linux.git
cd ton-linux
bash tools/check.sh
```

This verifies six hashes, the serial transcript, 134 checkpoint transitions and 961 message records. Install Acton 1.2.1 and run `bash tools/smoke.sh` to execute three tests covering arithmetic, register serialization and RAM boundaries.

### Replay Linux in TVM

The first launch downloads the pinned Linux archive (about 1.5 MB), verifies SHA-256 and applies the project changes. Files are cached in `guest-build/`. TVM uses Acton 1.2.1. If absent from PATH on glibc Linux x86-64 or ARM64, it is downloaded into the project directory. Use `python3 boot.py prepare` to materialize the files without booting. [Details](docs/REPRODUCE.md).

| Command | Expected stopping point |
|---|---|
| `python3 boot.py capped 1` | 13 messages, 100,000 instructions |
| `python3 boot.py tvm 2` | Two segments, 600,000 instructions |
| `python3 boot.py capped` | First kernel line |
| `python3 boot.py tvm` | Root prompt |

The two short runs were repeated with this harness. The historical full run took about 32 minutes in Acton tests. Allow several GiB for generated frames. The harness checks a scripted login and stops at the prompt. It does not open a live terminal.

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

The diagram shows manual stepping. Start and Continue can chain calls. The contract stores RAM sparsely. A 120-byte page fits in 960 bits, 17 pages form a group and 25 groups form a 51,000-byte block. Missing pages read as zero. The reference CPU supplies expected states for comparison. From the second segment onward, TVM resumes its own saved state.

## Repository guide

| Topic | Files |
|---|---|
| Setup | [Quick start](docs/QUICKSTART.md) · [Guest patches](guest/patches/) · [Checks](tools/check.sh) |
| CPU and devices | [Architecture](docs/ARCHITECTURE.md) · [RvCore.tolk](contracts/RvCore.tolk) · [Reference CPU](replay/reference/) |
| Storage and messages | [RAM layout](docs/MEMORY.md) · [Protocol](docs/PROTOCOL.md) · [types.tolk](contracts/types.tolk) |
| Results | [Experiments](docs/EXPERIMENTS.md) · [Gas tables](benchmarks/README.md) · [Evidence](evidence/README.md) |
| Reproduction | [Replay harness](replay/README.md) · [Verifier](benchmarks/verify.py) · [16 MiB loader](experiments/warm16/README.md) |
| Guest programs | [Catalog](examples/README.md) · [BusyBox](examples/busybox/) · [Tiny BASIC](examples/tiny-basic/) · [FSK](examples/radio-fsk/) · [gzip](examples/gzip-dynamic/) |
| Development | [Tests](tests/) · [CI](.github/workflows/check.yml) · [Contributing](CONTRIBUTING.md) · [Changes](CHANGELOG.md) · [Security](SECURITY.md) |

Original project code uses the [MIT license](LICENSE). The [reference implementation](replay/README.md) credits Charles Lohr. Linux, Buildroot and BusyBox retain their respective licenses.
