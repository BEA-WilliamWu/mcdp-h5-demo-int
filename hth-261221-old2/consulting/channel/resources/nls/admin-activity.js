define([], function() {
    "use strict";

    return new function() {
        return {
            root: {
                adminActivity: {
                    labels: {
                        heading: "Quick Links",
                        groups: {
                            OnBoarding: "Onboarding",
                            Approvals: "Approvals",
                            AccountAccess: "Accounts and Services",
                            FileUpload: "File Upload",
                            UserManagement: "User Management",
                            accountProfile: "Account Profile",
                            WorkflowManagement: "Approval Workflow Management",
                            ApprovalRules: "Approval Rules Management",
                            PartyAccountAccess: "Accounts and Services Access",
                            UserAccountAccess: "User Accounts and Services Access",
                            FileIdentifierMaintenance: "File Identifier Maintenance",
                            UserFileIdentifierMapping: "User File Identifier Mapping",
                            OriginationAdmin: "Origination Administrator",
                            WorkflowConfiguration: "Workflow Configuration",
                            ResourceAccess: "Resource Access",
                            PartyResourceAccess: "Party Resource Access",
                            UserResourceAccess: "User Resource Access",
                            Configuration: "Configuration",
                            OTHERS: "Others",
                            ServiceRequestsInfo: "Request Processing",
                            Feedback: "Feedback",
                            UserHelpDesk: "User Help Desk",
                            userRegistryInquiry: "e-Statement & e-Advice User Registration Overview",
                            dailyTransactionLimitMaintenance: "Daily Transaction Limit Maintenance",
                            manageBeneficiaries: "Manage Beneficiaries",
                            hostToHostManagement: "HTH Management",
                            hostToHostCertificate: "Management Host to Host Certificate",
                            IdMainenanceCreate: "ID Maintenance - Create",
                            activationLetterOnline: "Generate Online Activation Letter",
                            activationLetterOffline: "Generate Offline Activation Letter",
                            statementAdvicePrefSettings: "Statement/Advice Preference Settings"
                        }
                    }
                }
            },
            ar: true,
            es: true,
            pt: true,
            fr: true,
            zh_CN: true,
            cs: true,
            sv: true,
            en: false,
            "en-us": false,
            el: true,
            "zh-CN": true,
            "zh-Hant": true
        };
    };
});