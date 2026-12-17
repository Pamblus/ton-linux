# Contributing

Run `bash tools/check.sh` and `bash tools/smoke.sh`. Include Acton version, the smallest failing input and expected state in a bug report. Use synthetic fixtures for new tests.

For performance changes report the baseline commit, guest hashes, initial and final steps, execution mode, total and peak gas, and how final state equivalence was checked. Compare the same interval. Keep experimental loaders separate from the measured core. Explain any manifest update in the change description.

Do not upload credentials, private state or images with unresolved provenance.
