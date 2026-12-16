# BCO 261221 HTH private synonyms

Use this directory when the BCO datasource resolves HTH tables through private synonyms. It contains only the 7 Java files and 15 ORM XML files that remove the explicit `HTH_BEA` owner. All 22 files keep their original paths under `consulting/`.

## Apply the change

1. Start with the [261221 release](../hth-261221/). Compare any later local edits before merging.
2. Merge [consulting/](consulting/) into the same source tree. Apply both `middleware/projects/` and `config/orm/` together. Keep all other files in the destination.
3. Build the EAR and deploy it with the matching ORM configuration. The same build can be used in both environments when the database mappings are ready.

The Java queries and ORM mappings use unqualified table names. For example, `HTH_USER_PROFILE` resolves to the owner configured by the BCO private synonym. Confirm that the actual datasource accounts can resolve all 13 tables and have the required grants. See the [DBA runbook](../hth-261221/DBA-Runbook.md#optional-private-synonyms) for database setup. This directory contains no SQL.

## Verify or restore

Run `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS from this directory to verify the 22 files.

To return to explicit `HTH_BEA` references, restore the same 22 paths from [hth-261221/consulting/](../hth-261221/consulting/), then rebuild and deploy the matching Java and ORM versions together.
