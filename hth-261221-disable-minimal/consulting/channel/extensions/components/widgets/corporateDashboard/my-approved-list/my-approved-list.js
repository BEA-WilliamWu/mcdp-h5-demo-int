define([
    "knockout",
    "./model",
    "ojL10n!extensions/resources/nls/maker-work-box",
    "extensions/framework/js/utils/hth-transaction-helper",
    "extensions/components/approvals/admin-activity-log/model",
    "ojs/ojdatetimepicker",
    "ojs/ojselectcombobox",
    "framework/elements/api/nav-bar/loader",
    "ojs/ojvalidationgroup",
    "ojs/ojknockout-validation"
], function (ko, Model, resourceBundle, hthTransactionHelper, adminActivityLogModel) {
    "use strict";

    return function (rootParams) {
        const self = this;

        self.Nls = resourceBundle;

        rootParams.baseModel.registerElement(
            "action-widget"
        );

        rootParams.baseModel.registerComponent("transaction-detail", "approvals");
        rootParams.baseModel.registerComponent("admin-activity-log", "approvals");
        rootParams.baseModel.registerComponent("accounts-financial", "approvals");
        rootParams.baseModel.registerComponent("amount-financial", "approvals");
        rootParams.baseModel.registerComponent("accounts-non-financial", "approvals");
        rootParams.baseModel.registerComponent("beneficiary", "approvals");
        rootParams.baseModel.registerComponent("bulk", "approvals");
        rootParams.baseModel.registerComponent("payment-transactions", "approvals");
        rootParams.baseModel.registerComponent("biller-registration-approval", "approvals");
        rootParams.baseModel.registerComponent("electronic-bill-payments", "approvals");
        rootParams.baseModel.registerComponent("bulk-record", "approvals");
        rootParams.baseModel.registerComponent("non-account-bulk-record", "approvals");
        rootParams.baseModel.registerComponent("bulk-record-non-financial", "approvals");
        rootParams.baseModel.registerComponent("bulk-file-non-financial", "approvals");
        rootParams.baseModel.registerComponent("trade-finance-approval", "approvals");
        rootParams.baseModel.registerComponent("trade-finance-maintenance-approval", "approvals");
        rootParams.baseModel.registerComponent("other-transactions-approval", "approvals");
        rootParams.baseModel.registerComponent("forex-deal-transactions", "approvals");
        rootParams.baseModel.registerComponent("liquidity-management-approval", "approvals");

        self.totalCount = ko.observable(0);
        self.filterDateRange = ko.observable(false);
        self.refreshTransactionLog = ko.observable(true);
        self.widgetHeading = ko.observable();
        self.hostDate = ko.observable();
        self.fromDate = ko.observable();
        self.toDate = ko.observable();
        self.context = self;

        self.headerText = ko.computed(function () {
            if (self.Nls.makerDetails && self.Nls.makerDetails.labels && self.Nls.makerDetails.labels.header) {
                return rootParams.baseModel.format(self.Nls.makerDetails.labels.header, {
                    count: self.totalCount()
                });
            }

            if (self.Nls.labels && self.Nls.labels.header) {
                return rootParams.baseModel.format(self.Nls.labels.header, {
                    count: self.totalCount()
                });
            }

            if (self.Nls.approvedHeader) {
                return rootParams.baseModel.format("{header} ({count})", {
                    header: self.Nls.approvedHeader,
                    count: self.totalCount()
                });
            }

            return rootParams.baseModel.format("My Approval List ({count})", {
                count: self.totalCount()
            });
        });

        self.updateTabCount = function (tabId, actualCount) {
            if (!tabId || typeof actualCount !== "number") {
                return;
            }

            const rawTabId = typeof tabId === "function" ? tabId() : tabId,
                normalizedTabId = (typeof rawTabId === "string" ? rawTabId : "").toUpperCase().replace(/\-/g, "_"),
                baseTabId = normalizedTabId.replace(/^APPROVED_/, ""),
                fullTabId = "APPROVED_" + baseTabId,

             matchedOption = ko.utils.arrayFirst(self.menuCountOptions(), function (opt) {
                return opt.id === fullTabId || opt.id === baseTabId || opt.id === normalizedTabId || opt.id === rawTabId;
            });

            if (matchedOption) {
                if (ko.isObservable(matchedOption.count)) {
                    matchedOption.count(actualCount);
                } else {
                    matchedOption.count = ko.observable(actualCount);
                }

                let sum = 0;

                ko.utils.arrayForEach(self.menuCountOptions(), function (opt) {
                    sum += ko.utils.unwrapObservable(opt.count) || 0;
                });

                self.totalCount(sum);

                self.widgetHeading(self.headerText());

                if (rootParams.dashboard && rootParams.dashboard.headerName && !rootParams.dashboard.isDashboard() && rootParams.baseModel.small()) {
                    rootParams.dashboard.headerName(self.widgetHeading());
                }

                self.menuCountOptions.valueHasMutated();
                self.menuCountOptions(self.menuCountOptions().slice());
            }
        };

        if (rootParams.rootModel) {
            rootParams.rootModel.updateTabCount = self.updateTabCount;
        }

        self.txnType = ko.observable().extend({
            notify: "always"
        });

        self.loadModule = ko.observable();
        self.dataUpdated = ko.observable(false);
        self.txnListData = ko.observableArray([]);
        self.menuCountOptions = ko.observableArray();
        self.menuSelection = ko.observable();
        self.view = "approved";

        let expandCount = 0;

        self.uiOptions = {
            menuFloat: "left",
            fullWidth: false,
            defaultOption: self.menuSelection
        };

        //uncomment as required
        const financialTxn = [
            "ACCOUNT_FINANCIAL",
            "PAYMENTS",
            "BULK_FILE",
            "ELECTRONIC_BILL_PAYMENTS",
            "BULK_RECORD",
            "AMOUNT_FINANCIAL",
            "AMT_FINANCIAL_BULK_RECORD",
            "LIQUIDITY_MANAGEMENT",
            "BATCH_TRANSFER"
        ],
            nonFinancialTxn = [
                "ACCOUNT_NON_FINANCIAL"
                /** "PAYEE_BILLER",
                "NON_FINANCIAL_BULK_FILE",
                "NON_FINANCIAL_BULK_RECORD",
                "TRADE_FINANCE",
                "TRADE_FINANCE_MAINTENANCE",
                "FOREX_DEAL",

                "OTHER_TRANSACTION",
                "BILLER_MAINTENANCE" */

            ],
            nonFinancialTxnList = [],
            txnList = [
                "financialTxn",
                "nonFinancialTxn"
            ],

            financialTxnList = [];

        ko.utils.arrayPushAll(self.txnListData, txnList);

        self.comboBoxComponent = ko.observable().extend({
            loaded: false
        });

        self.financialTxnCount = ko.observable(0);
        self.nonFinancialTxnCount = ko.observable(0);

        self.processData = function (data) {
            self.totalCount(0);
            self.financialTxnCount(0);
            self.nonFinancialTxnCount(0);
            financialTxnList.length = 0;
            nonFinancialTxnList.length = 0;
            self.dataUpdated(false);
            ko.tasks.runEarly();
            self.menuCountOptions.removeAll();

            if (data && data.countDTOList && data.countDTOList.length) {
                for (let j = 0; j < data.countDTOList.length; j++) {
                    if (data.countDTOList[j].transactionType1) {
                        data.countDTOList[j].transactionType = data.countDTOList[j].transactionType1;
                    }

                    const count = (data.countDTOList[j].initiated || 0) + (data.countDTOList[j].approved || 0) + (data.countDTOList[j].rejected || 0),
                        record = {
                            label: self.Nls[data.countDTOList[j].transactionType],
                            id: "APPROVED_" + data.countDTOList[j].transactionType,
                            count: ko.observable(count)
                        };

                    if (rootParams.dashboard.appData.segment === "ADMIN" || rootParams.dashboard.appData.segment === "CORPADMIN") {
                        self.menuCountOptions.push(record);
                    } else if (financialTxn.indexOf(data.countDTOList[j].transactionType) > -1) {
                        financialTxnList.unshift(record);
                        self.financialTxnCount(self.financialTxnCount() + count);
                    } else if (nonFinancialTxn.indexOf(data.countDTOList[j].transactionType) > -1) {
                        financialTxnList.push(record);
                        self.nonFinancialTxnCount(self.nonFinancialTxnCount() + count);
                    }

                    self.totalCount(self.totalCount() + count);
                }

                self.widgetHeading(self.headerText());

                if (!rootParams.dashboard.isDashboard() && rootParams.baseModel.small()) {
                    rootParams.dashboard.headerName(self.widgetHeading());
                }

                if (rootParams.dashboard.appData.segment !== "ADMIN" && rootParams.dashboard.appData.segment !== "CORPADMIN") {
                    ko.utils.arrayPushAll(self.menuCountOptions, financialTxnList);
                }
            }

            if (rootParams.baseModel.large()) {
                const options = self.menuCountOptions();

                if (!options.length) {
                    self.menuSelection("");
                    self.loadModule("");
                } else if (options.some(function (option) {
                    return option.id === self.menuSelection();
                })) {
                    self.loadComponentData(self.menuSelection());
                } else {
                    self.menuSelection(options[0].id);
                }
            }

            ko.tasks.runEarly();
            self.dataUpdated(true);
        };

        self.setData = function (data, callback) {
            const segment = (rootParams.dashboard && rootParams.dashboard.appData && rootParams.dashboard.appData.segment) || "ADMIN";

            hthTransactionHelper.fetchHthState(segment).then(function (hthState) {
                const adminMaintenanceItem = data && data.countDTOList ? data.countDTOList.find(function (item) {
                    return item.transactionType === "ADMIN_MAINTENANCE" || item.transactionType1 === "ADMIN_MAINTENANCE";
                }) : null,
                count = adminMaintenanceItem ? (adminMaintenanceItem.initiated || 0) + (adminMaintenanceItem.approved || 0) + (adminMaintenanceItem.rejected || 0) : 0;

                if (hthState.ready && !hthState.enabled && adminMaintenanceItem && count > 0) {
                    const roleType = segment === "ADMIN" ? "A" : segment === "CORPADMIN" ? "A" : "P";

                    adminActivityLogModel.getTransactionList(self.view || "approved", self.fromDate && self.fromDate(), self.toDate && self.toDate(), roleType).done(function (detailData) {
                        if (detailData && Array.isArray(detailData.transactionDTOs)) {
                            const filteredList = hthTransactionHelper.filterTransactionList(detailData.transactionDTOs, false);

                            adminMaintenanceItem.approved = filteredList.length;
                            adminMaintenanceItem.initiated = 0;
                            adminMaintenanceItem.rejected = 0;
                        }

                        self.processData(data);

                        if (callback && typeof callback === "function") {
                            callback(self.totalCount());
                        }
                    }).fail(function () {
                        self.processData(data);

                        if (callback && typeof callback === "function") {
                            callback(self.totalCount());
                        }
                    });
                } else {
                    self.processData(data);

                    if (callback && typeof callback === "function") {
                        callback(self.totalCount());
                    }
                }
            });
        };

        self.txnType.subscribe(function (newValue) {
            self.menuCountOptions.removeAll();
            self.dataUpdated(false);
            ko.tasks.runEarly();

            if (newValue === "financialTxn") {
                ko.utils.arrayPushAll(self.menuCountOptions, financialTxnList);
            } else {
                ko.utils.arrayPushAll(self.menuCountOptions, nonFinancialTxnList);
            }

            if (rootParams.baseModel.large()) {
                self.menuSelection(self.menuCountOptions().length ? self.menuCountOptions()[0].id : "");
            }

            self.dataUpdated(true);
        });

        self.menuSelection.subscribe(function (newValue) {
            if (newValue) {
                self.loadComponentData(newValue);
            }
        });

        self.loadComponentData = function (newValue) {
            let value;

            if (!rootParams.baseModel.large()) {
                value = newValue.id;
            } else if (newValue === undefined && self.menuCountOptions() && self.menuCountOptions() && self.menuCountOptions().length > 0) {
                self.menuSelection(self.menuCountOptions()[0].id);
                value = self.menuCountOptions()[0].id;
            } else {
                value = newValue;
            }

            switch (value) {
                case "APPROVED_ADMIN_MAINTENANCE":
                    self.loadModule("admin-activity-log");
                    break;
                case "APPROVED_ACCOUNT_FINANCIAL":
                    self.loadModule("accounts-financial");
                    break;
                case "APPROVED_AMOUNT_FINANCIAL":
                    self.loadModule("amount-financial");
                    break;
                case "APPROVED_ACCOUNT_NON_FINANCIAL":
                    self.loadModule("accounts-non-financial");
                    break;
                case "APPROVED_PAYMENTS":
                    self.loadModule("payment-transactions");
                    break;
                case "APPROVED_BULK_FILE":
                    self.loadModule("bulk");
                    break;
                case "APPROVED_NON_FINANCIAL_BULK_FILE":
                    self.loadModule("bulk-file-non-financial");
                    break;
                case "APPROVED_NON_FINANCIAL_BULK_RECORD":
                    self.loadModule("bulk-record-non-financial");
                    break;
                case "APPROVED_PAYEE_BILLER":
                    self.loadModule("beneficiary");
                    break;
                case "APPROVED_BULK_RECORD":
                    self.loadModule("bulk-record");
                    break;
                case "APPROVED_AMT_FINANCIAL_BULK_RECORD":
                    self.loadModule("non-account-bulk-record");
                    break;
                case "APPROVED_TRADE_FINANCE":
                    self.loadModule("trade-finance-approval");
                    break;
                case "APPROVED_TRADE_FINANCE_MAINTENANCE":
                    self.loadModule("trade-finance-maintenance-approval");
                    break;
                case "APPROVED_FOREX_DEAL":
                    self.loadModule("forex-deal-transactions");
                    break;
                case "APPROVED_LIQUIDITY_MANAGEMENT":
                    self.loadModule("liquidity-management-approval");
                    break;
                case "APPROVED_OTHER_TRANSACTION":
                    self.loadModule("other-transactions-approval");
                    break;
                case "APPROVED_BILLER_MAINTENANCE":
                    self.loadModule("biller-registration-approval");
                    break;
                case "APPROVED_ELECTRONIC_BILL_PAYMENTS":
                    self.loadModule("electronic-bill-payments");
                    break;

                default:
                    self.loadModule("accounts-financial");
                    break;
            }

            if (!rootParams.baseModel.large()) {
                rootParams.dashboard.loadComponent(self.loadModule(), {
                    view: self.view,
                    countForHeader: ko.utils.unwrapObservable(newValue && newValue.count ? newValue.count : self.totalCount()),
                    fromDate: self.fromDate(),
                    toDate: self.toDate(),
                    updateTabCount: self.updateTabCount
                });
            }
        };

        self.showModule = function (module) {
            self.menuSelection(module.id);
            rootParams.dashboard.headerName(self.widgetHeading());
        };

        self.controls = {
            ctrl2: function () {
                if (self.filterDateRange()) {
                    self.filterDateRange(false);
                    expandCount++;
                } else {
                    self.filterDateRange(true);

                    if (!expandCount) {
                        self.toDate(null);
                        self.fromDate(null);
                    }
                }
            }
        };

        /**
         *
         * @param {string} onLoad true if the API is called onload
         * @returns
         */
        self.dateFilter = function (onLoad) {
            if (onLoad !== "onload") {
                if (!rootParams.baseModel.showComponentValidationErrors(document.getElementById("search-filter"))) {
                    return;
                }

                if (!self.fromDate() || !self.toDate()) {
                    rootParams.baseModel.showMessages(null, [self.Nls.dateError], "ERROR");

                    return;
                }
            }

            Model.updateProcessingTransactions().then(function () {
                const today = new Date(),
                    toDate = !self.filterDateRange() ? rootParams.baseModel.formatDate(today.toISOString(), "approvalListDate") : self.toDate(),
                    fromDate = !self.filterDateRange() ? rootParams.baseModel.formatDate(new Date(today.setDate(new Date().getDate() - 7)).toISOString(), "approvalListDate") : self.fromDate();

                self.toDate(toDate);
                self.fromDate(fromDate);
                Model.getTransactionsList(fromDate, toDate).then(self.setData);
            });
        };

        self.dateFilter("onload");

        rootParams.baseModel.refreshMyApprovedList.subscribe(function(newValue){
            if(newValue !== undefined){
                const today = new Date(),
                        toDate = rootParams.baseModel.formatDate(today.toISOString(), "approvalListDate"),
                        fromDate = rootParams.baseModel.formatDate(new Date(today.setDate(new Date().getDate() - 7)).toISOString(), "approvalListDate");

                    self.toDate(toDate);
                    self.fromDate(fromDate);
                    Model.getTransactionsList(fromDate, toDate).then(self.setData);
            }
        });

    };
});