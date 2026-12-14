# BCO 261221 HTH release overlay

This directory contains the 334 reviewed changes against BCO baseline `14c70fd0ba276a2f0d8c6b899d04ce71fa29c8d5`. It adds 240 files and modifies 94. Apply the paths relative to that baseline to reproduce delivery tree `ef02850808c84f34daf072cb55bd6f16b3596b7c`. The separate batch-job release is delivered from its own project.

The ordinary and Jenkins backend Ant inputs are from source commit `77c58646`. The ordinary backend adds HTH and its logger dependency. Jenkins uses its existing logger and adds HTH. The Windows-friendly ASCII comment conversion is from source commit `f579eac4` and keeps CRLF. The plain SQL revision is from source commit `30a83eca`.

From this directory, use `sha256sum -c SHA256SUMS` in Git Bash or Linux, or `shasum -a 256 -c SHA256SUMS` on macOS. The hashes are calculated from the original Git file bytes.

## Database release

Use the [DBA Runbook](DBA-Runbook.md) for the installation sequence, seven deployment binds, script-by-script explanation, acceptance checks and recovery decision table. The scripts are in [261221_BCOHTH](consulting/db/branch_change_history/261221_BCOHTH/).

The forward release uses plain SQL in the numbered scripts and the independent BM/CM flag script. Use the main installer to apply steps 00 through 10 with SQL*Plus before running the UI flag script. Both steps run in the same stopped maintenance window. The conditional fallback remains under the release directory's `fallback/` subdirectory.
