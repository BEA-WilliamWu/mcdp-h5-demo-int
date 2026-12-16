# BCO 261221 HTH onboarding

## Source and scope

Apply the contents of [consulting](consulting/) to the corresponding paths in the refreshed 261221 source tree. Review shared files against the target branch if it has moved since the baseline.

| Source repository | Revision |
| --- | --- |
| 261221 team baseline | `2f34ad6c018ebf0c9566cda768dca4a5f688abe8` |
| HTH integration including the H2H changes and certificate translations | `b23df8c3573528e8b3830989d9e13b3120bd6d05` |
| Numbered SQL templates, recovery scripts and optional policy grants | `c2677755` |

This overlay includes the two DSP support JARs under `consulting/middleware/lib/thirdparty/`. The two HTH regression tests under `consulting/tests/hth1955/` read the relocated SQL files. Run `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS from this directory to verify all 366 files under `consulting/`.

The H2H changes include the HTH transaction helper, approval and activity lists, dashboard counts, user review pages and localized quick links. Existing Inquiry remains in the baseline. HTH batch jobs ship separately.

## Build and validation

Both backend Ant files add the HTH module to the project list and EAR packaging. The Jenkins target already includes the logger. Check `APP-INF/lib/com.ofss.digx.cz.bea.module.hosttohost.jar` inside `obdx.cz.app.domain.ear`.

Local builds reproduced two baseline issues. The ordinary target could not resolve `BeaSystemOut`. The Jenkins target built successfully in an isolated check with the existing SnakeYAML 1.26 JAR first on the classpath. Verify the dependency order in the release environment.

The selected QTES2 user flows retain the known differences from the older toggle tests. Verify Code controls when onboarding is off and the account access summary when configuration is missing. The management page uses English text when no dedicated locale bundle exists.

## Database

Read the [DBA runbook](DBA-Runbook.md) before preparing a batch. Replace the entire previous `261221_BCOHTH/` directory in the release copy. Mixing the old and new SQL files can execute two installers. Retain the original scripts and journals for any prior installation.

| Login | Blank templates | Direct SQL files |
| --- | --- | --- |
| HTH table owner in UATC or production | [HTH](consulting/db/branch_change_history/261221_BCOHTH/HTH/) | 01 and 02 |
| BCO owner | [BCO](consulting/db/branch_change_history/261221_BCOHTH/BCO/) | 01 through 07 |

Connect directly as the HTH table owner in the intended PDB. The shared HTH scripts use the current schema without identifying the environment. Run HTH first, then connect as the local BCO table owner. BCO file 01 requires no account name. Only file 02 needs release values in the normal batch. Exclude all subfolders. Use the matching environment for the optional private synonyms and access checks under BCO. Table grants are a separate DBA request.

Use SQL*Plus. To repeat the installation, use the same prepared files and start the affected module from 01. Completed steps validate and skip their writes. A stopped 01 can resume after a recorded table or index. See the [retry rules](DBA-Runbook.md#repeating-a-batch-or-resuming-after-a-stop) for cases that require review.

### UATC BCO regression test

[Download the encrypted UATC package](HTH-261221-UATC-BCO-SMOKE-ONLY.7z). Release Engineering extracts it with 7-Zip using the separately supplied password. Follow the enclosed English execution instructions. The direct SQL files require no parameter entry. Verify the UATC connection before execution. This package contains temporary DSP values for UATC regression testing only.

For the earlier split BCO installation, keep all original database records. The numbered files automatically validate row contents, backups and ownership. They keep matching data and complete missing work. Changes to unrelated rows in the same block do not stop a retry. No separate check script is required. For older recorded adapter settings, the prepared BCO 02 verifies the original values during the first retry before fallback is enabled. Both modules support a retry from 01. An incompatible journal, a changed recorded object or a conflicting row stops execution. See [approved recovery](DBA-Runbook.md#approved-recovery-across-both-modules) for the order, including the optional BCO private synonym reversal.

Deploy the same EAR to UATC and production. Java queries and ORM mappings use HTH table names without a schema prefix. In each database, [private synonyms in the BCO datasource schema](DBA-Runbook.md#optional-private-synonyms) map all 13 HTH tables to the environment's owner. For example, `HTH_USER_PROFILE` resolves to `BEA_HTHUAT.HTH_USER_PROFILE` in UATC and `HTH_BEA.HTH_USER_PROFILE` in production. Verify the mappings and separate table grants before testing login, user lists, approvals and Inquiry.

Archive SHA-256 is `b0b61b36cadfb4291f539101bdec1c7fd44efe2ab49f30697a4ddc6e98412a61`.
