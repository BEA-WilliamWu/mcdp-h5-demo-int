# BCO 261221 HTH onboarding

## Source and scope

Apply the contents of [consulting](consulting/) to the corresponding paths in the refreshed 261221 source tree. Review shared files against the target branch if it has moved since the baseline.

| Source repository | Revision |
| --- | --- |
| 261221 team baseline | `2f34ad6c018ebf0c9566cda768dca4a5f688abe8` |
| HTH integration including the H2H changes and certificate translations | `b23df8c3573528e8b3830989d9e13b3120bd6d05` |

The production release changes 351 paths against the baseline, with 243 additions and 108 updates. The package also includes two regression test files under `consulting/tests/hth1955/` and two DSP JARs under `consulting/middleware/lib/thirdparty/`. All four match the local baseline. The UATC directory adds 14 SQL files and one DBA runbook from source revision `50afb469`. Run `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS from this directory to verify all 370 files under `consulting/`.

The H2H changes include the HTH transaction helper, approval and activity lists, dashboard counts, user review pages and localized quick links. Existing Inquiry remains in the baseline. HTH batch jobs ship separately.

## Build and validation

Both backend Ant files add the HTH module to the project list and EAR packaging. The Jenkins target already includes the logger. Check `APP-INF/lib/com.ofss.digx.cz.bea.module.hosttohost.jar` inside `obdx.cz.app.domain.ear`.

Local builds reproduced two baseline issues. The ordinary target could not resolve `BeaSystemOut`. The Jenkins target built successfully in an isolated check with the existing SnakeYAML 1.26 JAR first on the classpath. Verify the dependency order in the release environment.

The selected QTES2 user flows retain the known differences from the older toggle tests. Verify Code controls when onboarding is off and the account access summary when configuration is missing. The management page uses English text when no dedicated locale bundle exists.

## Database

Choose one environment. Start SQL*Plus in the selected directory and use its own installer, UI step and fallback. Keep writes stopped until acceptance or recovery is complete.

| Environment | HTH table owner | Directory and instructions |
| --- | --- | --- |
| Production | `HTH_BEA` | [261221_BCOHTH](consulting/db/branch_change_history/261221_BCOHTH/DBA-Runbook.md) |
| UATC | `BEA_HTHUAT` | [261221_BCOHTH/uatc](consulting/db/branch_change_history/261221_BCOHTH/uatc/DBA-Runbook.md) |

The UATC scripts change the database owner only. The Java queries and ORM mappings in this source still reference `HTH_BEA`. Verify that the UATC deployment resolves these references to the UATC objects before opening the application for testing. A profile query against an absent owner failed with `ORA-00942` in an isolated Oracle test.
