# Research scope

This emulator has not been audited for custody of funds or execution of arbitrary untrusted snapshots. Use local tests. The owner selects RAM and supplies the hash used by Seal. That check alone does not establish guest provenance.

Guest root is a user inside the emulated Linux machine. Contract authorization is enforced separately by sender checks. State and console data sent to a public chain may be visible to observers. Never type secrets into the guest.

Report sensitive issues privately to the maintainer using GitHub private vulnerability reporting if available. Keep private keys, live account state and personal data out of public issues.
