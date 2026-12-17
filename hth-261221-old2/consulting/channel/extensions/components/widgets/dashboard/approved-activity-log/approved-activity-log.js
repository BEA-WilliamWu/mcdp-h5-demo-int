define([
    "knockout",

    "ojL10n!resources/nls/generic"
], function(ko, resourceBundle) {
    "use strict";

    return function(rootParams) {
        const self = this;

        rootParams.baseModel.registerComponent("transactions-log", "approvals");
        rootParams.baseModel.registerComponent("accounts-financial", "approvals");
        rootParams.baseModel.registerComponent("accounts-non-financial", "approvals");
        rootParams.baseModel.registerComponent("beneficiary", "approvals");
        rootParams.baseModel.registerComponent("bulk", "approvals");
        rootParams.baseModel.registerComponent("payment-transactions", "approvals");
        rootParams.baseModel.registerComponent("bulk-record", "approvals");
        rootParams.baseModel.registerComponent("bulk-file-non-financial", "approvals");
        rootParams.baseModel.registerComponent("bulk-record-non-financial", "approvals");
        rootParams.baseModel.registerComponent("trade-finance-approval", "approvals");
        rootParams.baseModel.registerComponent("corporate-activity-log", "approvals");
        rootParams.baseModel.registerComponent("other-transactions-approval", "approvals");
        rootParams.baseModel.registerComponent("admin-activity-log", "approvals");
        rootParams.baseModel.registerComponent("bulk-file-admin", "approvals");
        rootParams.baseModel.registerComponent("bulk-record-admin", "approvals");
        rootParams.baseModel.registerComponent("forex-deal-transactions", "approvals");

        self.menuSelection = ko.observable();
        self.menuCountOptions = ko.observableArray();
        self.loadModule = ko.observable();
        self.toDate = ko.observable();
        self.fromDate = ko.observable();
        self.nls = resourceBundle;
        self.view = "approved";
        self.txnType = "act-log";

        self.updateTabCount = function (tabId, actualCount) {
            if (!tabId || typeof actualCount !== "number") {
                return;
            }

            const rawTabId = typeof tabId === "function" ? tabId() : tabId,
                normalizedTabId = (typeof rawTabId === "string" ? rawTabId : "").toUpperCase().replace(/\-/g, "_"),
                baseTabId = normalizedTabId.replace(/^APPROVED_/, "").replace(/ACT_?LOG$/, ""),
                fullTabId = baseTabId + self.txnType,

             matchedOption = ko.utils.arrayFirst(self.menuCountOptions(), function (opt) {
                return opt.id === fullTabId || opt.id === baseTabId || opt.id === normalizedTabId || opt.id === rawTabId;
            });

            if (matchedOption) {
                if (ko.isObservable(matchedOption.count)) {
                    matchedOption.count(actualCount);
                } else {
                    matchedOption.count = ko.observable(actualCount);
                }

                if (self.totalCount) {
                    let sum = 0;

                    ko.utils.arrayForEach(self.menuCountOptions(), function (opt) {
                        sum += ko.utils.unwrapObservable(opt.count) || 0;
                    });

                    self.totalCount(sum);
                }

                self.menuCountOptions.valueHasMutated();
                self.menuCountOptions(self.menuCountOptions().slice());
            }
        };

        if (rootParams.rootModel) {
            rootParams.rootModel.updateTabCount = self.updateTabCount;
        }

        self.menuSelection.subscribe(function(newValue) {
            switch (newValue) {
                case "ACCOUNT_FINANCIAL" + self.txnType:
                    self.loadModule("accounts-financial");
                    break;
                case "ACCOUNT_NON_FINANCIAL" + self.txnType:
                    self.loadModule("accounts-non-financial");
                    break;
                case "PAYMENTS" + self.txnType:
                    self.loadModule("payment-transactions");
                    break;
                case "BULK_FILE" + self.txnType:
                    self.loadModule("bulk");
                    break;
                case "NON_FINANCIAL_BULK_FILE" + self.txnType:
                    self.loadModule("bulk-file-non-financial");
                    break;
                case "PAYEE_BILLER" + self.txnType:
                    self.loadModule("beneficiary");
                    break;
                case "BULK_RECORD" + self.txnType:
                    self.loadModule("bulk-record");
                    break;
                case "NON_FINANCIAL_BULK_RECORD" + self.txnType:
                    self.loadModule("bulk-record-non-financial");
                    break;
                case "TRADE_FINANCE" + self.txnType:
                    self.loadModule("trade-finance-approval");
                    break;
                case "OTHER_TRANSACTION" + self.txnType:
                    self.loadModule("other-transactions-approval");
                    break;
                case "PARTY_MAINTENANCE" + self.txnType:
                    self.loadModule("corporate-activity-log");
                    break;
                case "ADMIN_MAINTENANCE" + self.txnType:
                    self.loadModule("admin-activity-log");
                    break;
                case "BULK_FILE_ADMIN" + self.txnType:
                    self.loadModule("bulk-file-admin");
                    break;
                case "BULK_RECORD_ADMIN" + self.txnType:
                    self.loadModule("bulk-record-admin");
                    break;
                case "FOREX_DEAL" + self.txnType:
                    self.loadModule("forex-deal-transactions");
                    break;
                default:
                    break;
            }

            if (!rootParams.baseModel.large()) {
                const selectedOpt = self.menuCountOptions().filter(function(obj) {
                    return obj.id === self.menuSelection();
                })[0];

                self.countForHeader = selectedOpt ? ko.utils.unwrapObservable(selectedOpt.count) : 0;
                rootParams.dashboard.loadComponent(self.loadModule(), self);
            }
        });
    };
});

// Request URL: http://localhost:7777/digx/v1/transactions?discriminator=ADMIN_MAINTENANCE&roleType=PA&locale=en
// Request URL: http://localhost:7777/digx/v1/transactions?discriminator=ADMIN_MAINTENANCE&roleType=PA&view=approved&locale=en