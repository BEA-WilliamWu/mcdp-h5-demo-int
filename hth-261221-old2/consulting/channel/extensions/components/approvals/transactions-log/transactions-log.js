define([
    "knockout",
    "./model",
    "ojL10n!extensions/resources/nls/transactions",
    "extensions/framework/js/utils/hth-transaction-helper",
    "extensions/components/approvals/admin-activity-log/model",
    "ojs/ojdatetimepicker",
    "ojs/ojbutton",
    "framework/elements/api/nav-bar/loader"
], function (ko, Model, resourceBundle, hthTransactionHelper, adminActivityLogModel) {
    "use strict";

    return function (rootParams) {
        const self = this;

        ko.utils.extend(self, rootParams.rootModel);
        self.Nls = resourceBundle;
        rootParams.baseModel.registerElement("action-widget");

        rootParams.baseModel.registerComponent("transaction-detail", "approvals");
        self.totalCount = ko.observable(0);
        self.filterDateRange = ko.observable(false);
        self.refreshTransactionLog = ko.observable(true);
        self.currentView = rootParams.rootModel.view !== undefined ? rootParams.rootModel.view : "";

        self.headerText = ko.computed(function () {
            if (!rootParams.dashboard.isDashboard()) {
                return undefined;
            }

            if (self.currentView === "approved") {
                return rootParams.baseModel.format(self.Nls.labels.myApprovedListHeader, {
                    count: self.totalCount()
                });
            }

            return rootParams.baseModel.format(self.Nls.labels.activityLogheader, {
                count: self.totalCount()
            });
        });

        self.currentSelection = ko.observable().extend({
            notify: "always"
        });

        let view;

        self.context = self;

        const financialTxn = [
            "ACCOUNT_FINANCIAL",
            "PAYMENTS",
            "BULK_FILE",
            "BULK_RECORD"
        ],
            nonFinancialTxn = [
                "ACCOUNT_NON_FINANCIAL",
                "PAYEE_BILLER",
                "NON_FINANCIAL_BULK_FILE",
                "NON_FINANCIAL_BULK_RECORD",
                "TRADE_FINANCE",
                "TRADE_FINANCE_MAINTENANCE",
                "OTHER_TRANSACTION"
            ],
            financialTxnList = [],
            nonFinancialTxnList = [];

        self.financialTxnCount = ko.observable(0);
        self.nonFinancialTxnCount = ko.observable(0);

        self.updateTabCount = function (tabId, actualCount) {
            if (!tabId || typeof actualCount !== "number") {
                return;
            }

            const rawTabId = typeof tabId === "function" ? tabId() : tabId,
                normalizedTabId = (typeof rawTabId === "string" ? rawTabId : "").toUpperCase().replace(/\-/g, "_"),
                baseTabId = normalizedTabId.replace(/^APPROVED_/, ""),
                fullTabId = baseTabId + (self.txnType || ""),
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

                if (rootParams.dashboard && rootParams.dashboard.headerName && !rootParams.dashboard.isDashboard() && rootParams.baseModel.small()) {
                    rootParams.dashboard.headerName(rootParams.baseModel.format(self.Nls.labels.activityLogheader, {
                        count: self.totalCount()
                    }));
                }

                self.menuCountOptions.valueHasMutated();
                self.menuCountOptions(self.menuCountOptions().slice());
            }
        };

        if (rootParams.rootModel) {
            rootParams.rootModel.updateTabCount = self.updateTabCount;
        }

        self.processData = function (data) {
            self.totalCount(0);
            self.financialTxnCount(0);
            self.nonFinancialTxnCount(0);
            financialTxnList.length = 0;
            nonFinancialTxnList.length = 0;
            self.menuCountOptions.removeAll();

            if (data.countDTOList && data.countDTOList.length) {
                data.countDTOList = data.countDTOList.sort((a, b) => {
                    if (a.transactionType < b.transactionType) {
                        return -1;
                    }

                    return 0;
                });

                for (let j = 0; j < data.countDTOList.length; j++) {
                    const count = (data.countDTOList[j].initiated || 0) + (data.countDTOList[j].approved || 0) + (data.countDTOList[j].rejected || 0) + (data.countDTOList[j].modified || 0),
                        currData = {
                            label: self.Nls.labels[data.countDTOList[j].transactionType],
                            id: data.countDTOList[j].transactionType + (self.txnType ? self.txnType : ""),
                            count: ko.observable(count)
                        };

                    if (rootParams.dashboard.appData.segment === "ADMIN" || rootParams.dashboard.appData.segment === "CORPADMIN") {
                        self.menuCountOptions.push(currData);
                    } else if (financialTxn.indexOf(data.countDTOList[j].transactionType) > -1) {
                        financialTxnList.push(currData);
                        self.financialTxnCount(self.financialTxnCount() + count);
                    } else if (nonFinancialTxn.indexOf(data.countDTOList[j].transactionType) > -1) {
                        nonFinancialTxnList.push(currData);
                        self.nonFinancialTxnCount(self.nonFinancialTxnCount() + count);
                    }

                    self.totalCount(self.totalCount() + count);
                }

                if (!rootParams.dashboard.isDashboard() && rootParams.baseModel.small()) {
                    rootParams.dashboard.headerName(rootParams.baseModel.format(self.Nls.labels.activityLogheader, {
                        count: self.totalCount()
                    }));
                }
            }

            if (rootParams.dashboard.appData.segment !== "ADMIN" && rootParams.dashboard.appData.segment !== "CORPADMIN") {
                if (self.currentSelection() === "financialTxn") {
                    ko.utils.arrayPushAll(self.menuCountOptions, financialTxnList);
                } else {
                    ko.utils.arrayPushAll(self.menuCountOptions, nonFinancialTxnList);
                }
            }

            if (rootParams.baseModel.large() && self.menuCountOptions().length > 0) {
                const hasSelected = self.menuCountOptions().some(function (opt) {
                    return opt.id === self.menuSelection();
                });

                if (!hasSelected || !self.menuSelection()) {
                    self.menuSelection(self.menuCountOptions()[0].id);
                }
            }
        };

        self.setData = function (data) {
            const segment = (rootParams.dashboard && rootParams.dashboard.appData && rootParams.dashboard.appData.segment) || "ADMIN";

            hthTransactionHelper.fetchHthToggle(segment).then(function (isHthEnabled) {
                const adminMaintenanceItem = data && data.countDTOList ? data.countDTOList.find(function (item) {
                    return item.transactionType === "ADMIN_MAINTENANCE" || item.transactionType1 === "ADMIN_MAINTENANCE";
                }) : null,
                count = adminMaintenanceItem ? (adminMaintenanceItem.initiated || 0) + (adminMaintenanceItem.approved || 0) + (adminMaintenanceItem.rejected || 0) + (adminMaintenanceItem.modified || 0) : 0;

                if (!isHthEnabled && adminMaintenanceItem && count > 0) {
                    const roleType = segment === "ADMIN" ? "A" : segment === "CORPADMIN" ? "A" : "P";

                    adminActivityLogModel.getTransactionList(self.currentView || "all", self.fromDate && self.fromDate(), self.toDate && self.toDate(), roleType).done(function (detailData) {
                        const rawList = detailData && detailData.transactionDTOs ? detailData.transactionDTOs : [],
                            filteredList = hthTransactionHelper.filterTransactionList(rawList, false);

                        if (self.currentView === "approved") {
                            adminMaintenanceItem.approved = filteredList.length;
                            adminMaintenanceItem.initiated = 0;
                            adminMaintenanceItem.rejected = 0;
                            adminMaintenanceItem.modified = 0;
                        } else if (self.currentView === "initiated") {
                            adminMaintenanceItem.initiated = filteredList.length;
                            adminMaintenanceItem.approved = 0;
                            adminMaintenanceItem.rejected = 0;
                            adminMaintenanceItem.modified = 0;
                        } else {
                            adminMaintenanceItem.initiated = filteredList.length;
                            adminMaintenanceItem.approved = 0;
                            adminMaintenanceItem.rejected = 0;
                            adminMaintenanceItem.modified = 0;
                        }

                        self.processData(data);
                    }).fail(function () {
                        self.processData(data);
                    });
                } else {
                    self.processData(data);
                }
            });
        };

        self.uiOptions = {
            menuFloat: "left",
            fullWidth: false,
            defaultOption: self.menuSelection
        };

        self.showModule = function (module) {
            rootParams.dashboard.headerName(rootParams.baseModel.format(self.Nls.labels.activityLogheader, {
                count: self.totalCount()
            }));

            self.menuSelection(module.id);
        };

        let flag = 1;

        self.setView = function (currentView, onLoad) {

            if (onLoad !== "onload" && self.filterDateRange()) {
                if (!rootParams.baseModel.showComponentValidationErrors(document.getElementById("search-filter"))) {
                    return;
                }

                if (!self.fromDate() || !self.toDate()) {
                    rootParams.baseModel.showMessages(null, [self.Nls.dateError], "ERROR");

                    return;
                }
            }

            // To be called only once

            if (flag === 1) {
                flag = 0;

                if (currentView === "viewer") {
                    view = "all";
                } else if (currentView === "approved") {
                    view = currentView;
                } else {
                    view = "created";
                }

                const today = new Date(),
                    toDate = !self.filterDateRange() ? rootParams.baseModel.formatDate(today.toISOString(), "approvalListDate") : self.toDate(),
                    fromDate = !self.filterDateRange() ? rootParams.baseModel.formatDate(new Date(today.setDate(new Date().getDate() - 7)).toISOString(), "approvalListDate") : self.fromDate();

                self.toDate(toDate);
                self.fromDate(fromDate);

                Model.getTransactionsList(view, rootParams.dashboard.appData.segment === "ADMIN" ? "A" : rootParams.dashboard.appData.segment === "CORPADMIN" ? "A" : "P", fromDate, toDate).then(function (data) {
                    self.setData(data);
                    self.currentSelection.valueHasMutated();
                });
            }

        };

        self.controls = {
            ctrl2: function () {
                if (self.filterDateRange()) {
                    self.filterDateRange(false);
                } else {
                    self.filterDateRange(true);
                    self.toDate(null);
                    self.fromDate(null);
                }
            }
        };

        self.dateFilter = function () {
            if (!rootParams.baseModel.showComponentValidationErrors(document.getElementById("search-filter"))) {
                return;
            }

            if (!self.fromDate() || !self.toDate()) {
                rootParams.baseModel.showMessages(null, [self.Nls.dateError], "ERROR");

                return;
            }

            const today = new Date(),
                toDate = !self.filterDateRange() ? rootParams.baseModel.formatDate(today.toISOString(), "approvalListDate") : self.toDate(),
                fromDate = !self.filterDateRange() ? rootParams.baseModel.formatDate(new Date(today.setDate(new Date().getDate() - 7)).toISOString(), "approvalListDate") : self.fromDate();

            self.toDate(toDate);
            self.fromDate(fromDate);

            Model.getTransactionsList(view, rootParams.dashboard.appData.segment === "ADMIN" ? "A" : rootParams.dashboard.appData.segment === "CORPADMIN" ? "A" : "P", self.fromDate(), self.toDate()).then(function (data) {
                self.refreshTransactionLog(false);
                ko.tasks.runEarly();
                self.setData(data);
                self.refreshTransactionLog(true);
            });
        };

        self.showFilterDateRange = function () {
            self.filterDateRange(!self.filterDateRange());
        };

        self.currentSelection.subscribe(function (newValue) {
            if (rootParams.dashboard.appData.segment !== "ADMIN" && rootParams.dashboard.appData.segment !== "CORPADMIN") {
                self.menuCountOptions.removeAll();
            }

            if (newValue === "financialTxn") {
                ko.utils.arrayPushAll(self.menuCountOptions, financialTxnList);
            } else if (newValue === "nonfinancialTxn") {
                ko.utils.arrayPushAll(self.menuCountOptions, nonFinancialTxnList);
            }

            if (rootParams.baseModel.large() && self.menuCountOptions().length > 0) {
                self.menuSelection(self.menuCountOptions()[0].id);
            }
        });
    };
});