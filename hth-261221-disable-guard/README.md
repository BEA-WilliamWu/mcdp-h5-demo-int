# BCO 261221 with HTH onboarding disabled

Use these sources to run BCO before the HTH onboarding schema, grants or private synonyms are available. Both portals must be off for this scenario. BCO still needs its own database, configuration, permissions and normal application dependencies. This directory includes no DBA scripts and changes no environment settings.

## Prepare the release

1. Start with the full 261221 application and merge the [HTH release](../hth-261221/consulting/). For deployments using private synonyms, also merge the [synonym sources](../hth-261221-synonyms/consulting/). The 22 synonym paths and the 24 paths in this directory do not overlap.
2. Merge [consulting/](consulting/) from this directory last. Preserve all other files. Compare later team edits before merging shared files. In particular, [dashboard.js](consulting/channel/framework/elements/core/dashboard/dashboard.js) is based on the 261221 framework file at `14c70fd0`. The other existing files use the MCDP release at `1ea9410`.
3. Build the backend and channel. Deploy `obdx.cz.app.domain.ear`, the matching `config_cz` mappings and the channel assets together. The SMS adapter requires the new `listUsersDataBcoOnly` query in [UserExtensionData.orm.xml](consulting/config/orm/eclipselink/mappings/cz/sms/user/UserExtensionData/UserExtensionData.orm.xml). Deploying only the EAR can cause a missing named query.
4. Before opening traffic, confirm the two BCO settings below. Refresh the application configuration and channel caches as appropriate and start fresh sessions in both portals.

| BCO setting | Value before HTH installation |
| --- | --- |
| `ENABLE_HTH_CM_ONBOARDING` | `N` |
| `ENABLE_HTH_BM_ONBOARDING` | `N` |

The settings come from `DIGX_CZ_FW_CONFIG_ALL_O` under `DayOneConfig` for the active business unit, normally `OBDX_BU`. Use uppercase `Y` or `N`. Missing values and failed toggle reads default to off. Disabling only one portal leaves the other portal able to access HTH. Keep both off until the selected HTH owner, table access and service configuration are ready.

## What changes

- Login, menu and user maintenance skip onboarding profile, management, certificate and account grant lookups when disabled. The user search keeps all 11 result columns and reports BCO with a null CloseID. Ordinary BCO permissions still apply.
- The dashboard, Profile menu, user forms and access summary check the portal setting before requesting Code details or onboarding data. Password status returns `NOT_APPLICABLE` for an authorized request while off. Direct onboarding operations and marked HTH or Code approval requests are blocked.
- Existing BCO tasks and released Inquiry remain separate. Standalone HTH batch jobs are outside this change. The new copy of the SMS repository adapter omits three unused connection constants.

Use this for a BCO environment awaiting HTH installation. In off mode, user lists cannot distinguish existing HTH profiles through onboarding tables. Do not remove an active HTH schema or rely on this setting to migrate existing users or settle pending requests. With onboarding enabled, HTH database errors still surface.

## Release checks

- Sign in to CM and BM with ordinary BCO users. Check the dashboard, Profile, user search, create, update, approval and Inquiry. Verify no onboarding status or Code request is made and no missing HTH table appears in application logs.
- Confirm a saved HTH request cannot be processed as a BCO change. Check that ordinary BCO requests are still available.
- When HTH is ready, validate the selected owner or synonyms and permissions first. Enable the intended portal and test user identification, Code issuance, approval and password setup.
- To roll back, restore the prior matched backend, configuration and channel build. The prior HTH-enabled application can query HTH tables even with the UI switches off. Use a known BCO-only build if those tables are unavailable.

Verify the 24 source files from this directory with `sha256sum -c SHA256SUMS` in Git Bash or `shasum -a 256 -c SHA256SUMS` on macOS.
