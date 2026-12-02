# BCO BM and CM Technical Release for HTH MVP1

## 1. Release information

This page supplements step 2.1 of Batch 1 in *15.1 MVP1 Technical Deployment (DRAFT)*. It lists the SQL scripts and `cdc-application` components for BCO, together with the deployment, verification and fallback steps.

| Item | Details |
|---|---|
| Environment and scope | Production (PRD). HTH customer onboarding in the BCO Bank Portal (BM) and Corporate Portal (CM). |
| BCO technical deployment | 14 December 2026 is the Batch 1 target. The proposed launch setting is to hide HTH onboarding in both portals. Confirm the setting before deployment. |
| DSP dependency and customer activation | DSP and the Logon API are scheduled for Batch 2 on 28 December 2026. The date for opening HTH to BCO customers is TBC. |
| Release version | TBC. Record the approved `cdc-application` tag or commit, BM/CM web package versions, backend EAR versions and matching configuration versions. |
| Fallback version | TBC. Record the current production web packages, EARs, configuration versions and database recovery point. |
| Related pages | *15.1 MVP1 Technical Deployment (DRAFT)*, Batch 1, and *HTH MVP1 Release - v1.0*, Deployment Components. |

## 2. Release components

### 2.1 SQL scripts

Both scripts are under `consulting/db/branch_change_history/hosttohost/`.

| Order | Script relative to the directory above | Purpose |
|---|---|---|
| 1 | `hth_onboarding.sql` | First production installation. The script assumes that BCO and Inquiry are already deployed and that none of the 13 HTH business tables exists. It installs the schema and BCO business configuration. |
| 2 | `story/20261111-BCOHTH-1442&1950/HTH_ONBOARDING_UI_TOGGLES.sql` | Creates separate BM and CM onboarding switches in `DIGX_CZ_FW_CONFIG_ALL_O`. Missing entries default to `N`. Existing values are preserved. |

**First-install script contents**

| Script sections | Changes |
|---|---|
| 00–02 Database and API catalogue | Check the production baseline and permissions. Create 13 tables in `HTH_BEA` for the API catalogue and URIs, company onboarding and approval requests, UAM Client IDs, certificates and certificate requests, user profiles, account and API access, and API Password Codes. Populate the API catalogue and URI mappings. |
| 03–10 Business resources and permissions | Configure resources, tasks and adapters for BM company onboarding, CM certificate management, user account and API access, Code generation, and password setup and reset. Configure task authentication mappings and bind the approved BM Maker and Approver policies. |
| 11–17 Notifications and audit | Configure notifications for company enablement, disablement and changes, successful password setup or reset, Code approval by email, and user access changes. Add HTH audit categories and the high-risk certificate task. |
| 18–19 Integration settings and database access | Add missing DSP connection and Code encryption settings while preserving existing DSP configuration values. Grant the BCO runtime account access to the required HTH tables. |

### 2.2 `cdc-application` code

Portal code is under `consulting/channel/extensions/`. Backend Java code is under `consulting/middleware/projects/`.

| Function | Main source location | Release scope |
|---|---|---|
| BM company onboarding | Portal `components/host-to-host/` | Search for a company's HTH configuration, enable, disable or amend the service, view details and review the request before submission. BM validates the company Client ID through DSP during enablement. |
| CM certificates, accounts and API access | Portal `components/corporate-host-to-host/` and `components/account-access-management/` | Maintain HTH certificates, link accounts to a user, assign APIs to each account and display the resulting permissions on the summary and review screens. |
| CM users and API Password | Portal `components/user-management/` and `components/host-to-host/api-password/` | Create, view and edit HTH users. Generate a Code and display its purpose, status and expiry. Once the Code is approved and active, the user can set or reset the password in Profile. Release `transport.js` and `dsp-encrypt.js` together in the same web package. |
| Approvals, activity and audit | Portal approval and audit screens, with backend modules `module.approval`, `module.access` and `module.common` | Display the user channel in My Approval List, Activity Log and Audit Log. Filter HTH onboarding options in the Audit Log Activity and High Risk Transaction lists according to the current portal's switch. |
| HTH business services and external calls | Backend `module.hosttohost`, `appx.service.rest` and `extxface.app.impl` | Provide REST services for company onboarding, certificates, user access and passwords. Handle Code reservation and consumption, DSP public key retrieval, password submission and recording of the outcome. |
| ORM mappings | `cfg/cz-hosttohost.cfg.xml` and `mappings/cz/hosttohost/` under `consulting/config/orm/eclipselink/` | Map HTH entities to their production database tables. Deliver the mappings with the matching runtime configuration. |

**Deployment artifacts**

| Artifact | Contents |
|---|---|
| BM and CM web packages | Portal pages, JavaScript, styles and language resources. |
| `obdx.cz.app.domain.ear` | HTH business module `com.ofss.digx.cz.bea.module.hosttohost.jar`, REST services and related BCO business modules. |
| `obdx.cz.extsystem.domain.ear` | External system adapters, including `com.ofss.digx.cz.bea.extxface.app.impl.jar` for calls from BCO to DSP. |
| `obdx.cz.thirdparty.app.domain.ear` | Shared third-party dependencies. Confirm whether to deploy this EAR by comparing the approved version with the production baseline. |
| `config` and `config_cz` | Runtime configuration for the EARs. The HTH ORM mappings are delivered in `config_cz`. |

## 3. Deployment steps

1. **Confirm the versions and database baseline.** Record the release and fallback versions. The DBA confirms the first-install prerequisites, runtime account permissions, production settings and database recovery point. If any target HTH tables already exist, reconcile the schema and confirm the applicable script before proceeding.
2. **Install the database changes.** Stop the affected applications during the change window. Use a dedicated deployment session to run `hth_onboarding.sql` in UTF-8 script mode in SQLcl or SQL*Plus. Verify the 13 tables, runtime grants, Maker and Approver mappings and notification configuration. If execution stops on an error, identify which DDL statements have committed before selecting the recovery steps.
3. **Configure the portal switches.** Run `HTH_ONBOARDING_UI_TOGGLES.sql`. Read back `ENABLE_HTH_BM_ONBOARDING` and `ENABLE_HTH_CM_ONBOARDING` under `DayOneConfig` for `OBDX_BU`. If the proposed closed setting is adopted, confirm that both values are `N`. Check any entries that existed before deployment.
4. **Deploy the applications and restore service.** Deploy the approved EARs with their matching configuration and install the web packages on the respective BM and CM web servers. Refresh the applicable caches, start the services and verify the versions served by each portal.

## 4. Verification and acceptance criteria

| Stage | Checks and expected result |
|---|---|
| Batch 1 technical verification | Confirm that the WebLogic applications start, the data sources are available, the runtime account can access the HTH tables and the ORM mappings load. Verify the BM and CM web versions and read back both switch values. |
| Batch 1 business health check | BDD verifies BM and CM login, the existing User Management Maker/Checker workflow and Audit Log search. With a portal's switch set to `N`, its HTH onboarding entry points and onboarding options in both audit lists are hidden. Pass when BM and CM operate as expected, with no Critical or High production defects and no customer impact. |
| Before HTH activation | Verify the production `DSP.SERVICE_URL` and internal APIC subscription. Confirm that BM can call `POST /client/v1/exists` and CM can call `POST /password/v1/public-key` and `POST /password/v1/modification`. |
| Controlled HTH activation | Use an approved test account to verify BM Client ID validation, CM Code generation and checker approval, and password setup or reset. Verify that the new password works through the HTH Logon API. Record the end-to-end result before extending access as approved. |

## 5. Fallback

- **HTH visibility issue.** Set the affected portal's switch to `N`, refresh the applicable cache and verify the menus and audit lists. The switch controls UI visibility only.
- **BCO version rollback.** Restore the previous production BM and CM web packages, EARs and matching configuration. Oracle DDL commits implicitly. The DBA determines database recovery from the changes already applied and the recorded recovery point.
- **Post-fallback verification.** The technical team checks application startup, database connectivity and portal versions. BDD repeats the login, User Management approval and Audit Log checks. Record the outcome in the parent page's Batch 1 fallback checklist.
