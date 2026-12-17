# Serial console and timer

[Technical index](SPEC.md) · [Device fields](../contracts/types.tolk) · [MMIO handler](../contracts/RvCore.tolk)

| Guest address | Access | Behavior |
|---|---|---|
| 0x10000000 | Read / write | Consume one pending input byte or append the low byte to output |
| 0x10000005 | Read | 0x60 idle, 0x61 when input is pending |
| 0x11000000 | Write | Accepts a zero write |
| 0x11004000 / 0x11004004 | Write | Low and high halves of the timer compare value |
| 0x1100bff8 / 0x1100bffc | Read | Low and high halves of virtual time |

## Reading a command result

Decode output() as Devices. Read output keys 0 through bytesWritten − 1 as bytes in order. Save those bytes before sending another Keys or Start message. Both reset the output dictionary. The 4,097th output byte triggers exit 153.

The core shifts each output byte into a 32-bit tail. The value 0x7e202320 spells `~ # ` with a final space. When input is exhausted and the tail matches, execution enters the waiting state. A changed prompt may go undetected. A program printing those same bytes can trigger an early stop. Clients should bound message chains and check the actual transcript.

## Virtual time

The timer follows guest instruction progress. Let tick be the current step, idle the accumulated sleep adjustment and phase the device sampling offset.

```text
offset = (tick - phase) & 1023
time   = floor((tick + idle - offset) / 20)
```

At offset zero the core checks a nonzero compare value, bit 7 of mie, bit 3 of machine status and time strictly greater than compare. It saves the PC, sets cause 0x80000007 and enters mtvec. WFI advances idle in multiples of 1,024 when the timer is armed. These virtual ticks do not measure host seconds or blockchain block time.
