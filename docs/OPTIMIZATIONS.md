# Where the gas goes

[Technical index](SPEC.md) · [Core source](../contracts/RvCore.tolk) · [Historical comparisons](../benchmarks/README.md)

## Data page locality

The execution loop keeps two data pages with separate dirty flags. A hit on the alternate page swaps the slots. On a miss, the displaced dirty page is flushed. A store invalidates a matching instruction-page cache entry. Both dirty slots are flushed before the state is saved. This reduces dictionary updates when a loop alternates between two pages.

## Specialized instruction sequences

The tryLoad50 helper checks machine words across pages 7973–7975 before executing a CRC-style lookup sequence. It consults cached pages and rejects out-of-range or misaligned loads. The caller also checks instruction budget, timer phase and gas. A changed kernel can lose this fast path even when it boots correctly.

## Reading the numbers

The V4 → V5 direct zero-fill window fell from 447,402,676 to 21,584,003 gas. The copy window rose from 175,471,491 to 176,005,714. These windows measure different code paths. The [experiment log](EXPERIMENTS.md) distinguishes isolated guest startup changes from complete runs.

For a new optimization, pin the image, device tree and initial state. Compare the same end step and execution mode, verify registers, memory and UART, then report both total and peak gas.
