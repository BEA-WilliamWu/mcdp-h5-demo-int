# BCO 261221 HTH onboarding

## Source and scope

Apply the contents of [consulting](consulting/) to the corresponding paths in the refreshed 261221 source tree. Review shared files against the target branch if it has moved since the baseline.

| Source repository | Revision |
| --- | --- |
| 261221 team baseline | `2f34ad6c018ebf0c9566cda768dca4a5f688abe8` |
| HTH integration including the H2H changes and certificate translations | `b23df8c3573528e8b3830989d9e13b3120bd6d05` |
| Owner-specific SQL, rollback scripts and updated regression test paths | `3067e629` |

This overlay includes the two DSP support JARs under `consulting/middleware/lib/thirdparty/`. The two HTH regression tests under `consulting/tests/hth1955/` read the relocated SQL files. Run `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS from this directory to verify all 367 files under `consulting/`.

The H2H changes include the HTH transaction helper, approval and activity lists, dashboard counts, user review pages and localized quick links. Existing Inquiry remains in the baseline. HTH batch jobs ship separately.

## Build and validation

Both backend Ant files add the HTH module to the project list and EAR packaging. The Jenkins target already includes the logger. Check `APP-INF/lib/com.ofss.digx.cz.bea.module.hosttohost.jar` inside `obdx.cz.app.domain.ear`.

Local builds reproduced two baseline issues. The ordinary target could not resolve `BeaSystemOut`. The Jenkins target built successfully in an isolated check with the existing SnakeYAML 1.26 JAR first on the classpath. Verify the dependency order in the release environment.

The selected QTES2 user flows retain the known differences from the older toggle tests. Verify Code controls when onboarding is off and the account access summary when configuration is missing. The management page uses English text when no dedicated locale bundle exists.

## Database

Open the [DBA runbook](consulting/db/branch_change_history/261221_BCOHTH/DBA-Runbook.md). Use two dedicated owner sessions in the selected PDB. Verify the BCO prechecks, install the HTH tables, apply the shared BCO configuration, then run the BCO UI flags. Keep writes stopped until acceptance or recovery is complete.

| Login | Directory | Scope |
| --- | --- | --- |
| BCO configuration owner in either environment | [BCO](consulting/db/branch_change_history/261221_BCOHTH/BCO/) | Configuration, messages, notifications, flags and BCO recovery |
| PROD `HTH_BEA` | [HTH_BEA/prod](consulting/db/branch_change_history/261221_BCOHTH/HTH_BEA/prod/) | Tables, grants, API catalogue and HTH recovery |
| UATC `BEA_HTHUAT` | [HTH_BEA/uatc](consulting/db/branch_change_history/261221_BCOHTH/HTH_BEA/uatc/) | Tables, grants, API catalogue and HTH recovery |

In an existing checkout, remove the superseded combined SQL files at the release root and the previous top-level `uatc/` copy when applying this layout. If a database already started the combined installer, use its matching fallback from MCDP commit `2ff3d5a`. For a new split installation, run the HTH recovery check before BCO recovery and perform the HTH cleanup last.

Java queries and ORM mappings in this release still reference `HTH_BEA`. Before UATC testing, verify that the deployed application resolves these references to the objects in `BEA_HTHUAT`. A profile query against an absent owner raised `ORA-00942` in an isolated Oracle test.
