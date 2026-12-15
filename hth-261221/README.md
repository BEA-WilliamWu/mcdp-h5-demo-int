# BCO 261221 HTH onboarding

## Source and scope

Apply the contents of [consulting](consulting/) to the corresponding paths in the refreshed 261221 source tree. Review shared files against the target branch if it has moved since the baseline.

| Source repository | Revision |
| --- | --- |
| 261221 team baseline | `2f34ad6c018ebf0c9566cda768dca4a5f688abe8` |
| HTH integration including the H2H changes and certificate translations | `b23df8c3573528e8b3830989d9e13b3120bd6d05` |

The release changes 351 paths against the baseline, with 243 additions and 108 updates. The package also includes two regression test files under `consulting/tests/hth1955/` and two DSP JARs under `consulting/middleware/lib/thirdparty/`. All four match the local baseline. Run `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS from this directory to verify all 355 files under `consulting/`.

The H2H changes include the HTH transaction helper, approval and activity lists, dashboard counts, user review pages and localized quick links. Existing Inquiry remains in the baseline. HTH batch jobs ship separately.

## Build and validation

Both backend Ant files add the HTH module to the project list and EAR packaging. The Jenkins target already includes the logger. Check `APP-INF/lib/com.ofss.digx.cz.bea.module.hosttohost.jar` inside `obdx.cz.app.domain.ear`.

Local builds reproduced two baseline issues. The ordinary target could not resolve `BeaSystemOut`. The Jenkins target built successfully in an isolated check with the existing SnakeYAML 1.26 JAR first on the classpath. Verify the dependency order in the release environment.

The selected QTES2 user flows retain the known differences from the older toggle tests. Verify Code controls when onboarding is off and the account access summary when configuration is missing. The management page uses English text when no dedicated locale bundle exists.

## Database

Follow the [DBA runbook](consulting/db/branch_change_history/261221_BCOHTH/DBA-Runbook.md) for the seven deployment inputs, execution sequence, checks and recovery decisions. The [release directory](consulting/db/branch_change_history/261221_BCOHTH/) includes the installer, steps 00 through 10, the separate BM and CM flags and the fallback script. Run the installer before the flags in the same maintenance window with writes stopped. Keep the numbered scripts beside the installer and retain the fallback subdirectory.
