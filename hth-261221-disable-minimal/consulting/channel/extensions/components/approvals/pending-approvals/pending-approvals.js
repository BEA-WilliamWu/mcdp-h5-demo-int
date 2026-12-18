define([
    "knockout",
    "jquery",
    "ojs/ojcore",
    "./model",
    "ojL10n!extensions/resources/nls/pending-approvals",
    "ojL10n!extensions/resources/nls/latest-pending-approvals",
    "extensions/framework/js/utils/hth-transaction-helper",
    "ojs/ojtable",
    "ojs/ojpagingcontrol",
    "ojs/ojpagingtabledatasource",
    "ojs/ojarraytabledatasource",
    "ojs/ojpopup",
    "framework/elements/api/nav-bar/loader",
    "framework/elements/api/date-time/loader"
], function (ko, $, oj, PendingApprovalModel, resourceBundle, latestPendingApprovalResourceBundle, hthTransactionHelper) {
    "use strict";

    return function (rootParams) {
        const self = this;

        self.loadModule = ko.observable(rootParams.rootModel.params && rootParams.rootModel.params.parent.loadModule ? rootParams.rootModel.params.parent.loadModule : "");
        self.transactionListLoaded = ko.observable(false);
        self.transactionList = ko.observableArray();
        self.Nls = resourceBundle;
        self.nls = latestPendingApprovalResourceBundle;
        self.menuSelection = ko.observable();
        self.menuCountOptions = ko.observableArray();
        self.isPendingApproval = true;

        self.uiOptions = {
            menuFloat: "left",
            fullWidth: false,
            defaultOption: self.menuSelection
        };

        self.totalCountVar = 0;
        self.totalCount = ko.observable(0);
        self.widgetHeading = ko.observable("");
        self.countForHeader = ko.observable();

        self.currentSelection = ko.observable("financialTxn").extend({
            notify: "always"
        });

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
                "FOREX_DEAL",
                "LIQUIDITY_MANAGEMENT",
                "OTHER_TRANSACTION"
            ],
            financialTxnList = [],
            nonFinancialTxnList = [];

        self.financialTxnCount = ko.observable(0);
        self.nonFinancialTxnCount = ko.observable(0);
        ko.utils.extend(self, rootParams.rootModel);
        rootParams.baseModel.registerElement("action-widget");
        rootParams.baseModel.registerComponent("batch-process-approvals", "approvals");

        rootParams.baseModel.registerComponent("transaction-detail", "approvals");

        self.updateTabCount = function (tabId, actualCount) {
            if (!tabId || typeof actualCount !== "number") {
                return;
            }

            const rawTabId = typeof tabId === "function" ? tabId() : tabId,
                normalizedTabId = (typeof rawTabId === "string" ? rawTabId : "").toUpperCase().replace(/\-/g, "_"),
                baseTabId = normalizedTabId.replace(/_PENDING$/, ""),
                fullTabId = baseTabId + "_PENDING",

             matchedOption = ko.utils.arrayFirst(self.menuCountOptions(), function (opt) {
                return opt.id === fullTabId || opt.id === baseTabId || opt.id === normalizedTabId || opt.id === rawTabId;
            });

            if (matchedOption) {
                const previousCount = ko.utils.unwrapObservable(matchedOption.count) || 0;

                if (ko.isObservable(matchedOption.count)) {
                    matchedOption.count(actualCount);
                } else {
                    matchedOption.count = ko.observable(actualCount);
                }

                self.totalCount(self.totalCount() - previousCount + actualCount);

                self.widgetHeading(rootParams.baseModel.format(self.Nls.pendingApprovalsDetails.labels.header, {
                    count: self.totalCount()
                }));

                if (!rootParams.dashboard.isDashboard() && rootParams.baseModel.small()) {
                    rootParams.dashboard.headerName(self.widgetHeading());
                }

                self.menuCountOptions.valueHasMutated();
                self.menuCountOptions(self.menuCountOptions().slice());
            }
        };

        if (rootParams.rootModel) {
            rootParams.rootModel.updateTabCount = self.updateTabCount;
        }

        self.processCountData = function (data, args) {
            self.financialTxnCount(0);
            self.nonFinancialTxnCount(0);
            financialTxnList.length = nonFinancialTxnList.length = 0;
            self.menuCountOptions.removeAll();
            self.totalCount(self.totalCountVar = 0, self.totalCountVar);

            if (data && data.countDTOList && data.countDTOList.length) {
                data.countDTOList = data.countDTOList.sort((a, b) => {
                    if (a.transactionType < b.transactionType) {
                        return -1;
                    }

                    return 0;
                });

                for (let j = 0; j < data.countDTOList.length; j++) {
                    const count = data.countDTOList[j].pendingApproval || 0;

                    if (data.countDTOList[j].transactionType) {
                        const currData = {
                            label: self.Nls.pendingApprovalsDetails.labels[data.countDTOList[j].transactionType],
                            id: data.countDTOList[j].transactionType + "_PENDING",
                            count: ko.observable(count)
                        };

                        if (rootParams.dashboard.appData.segment === "ADMIN" || rootParams.dashboard.appData.segment === "CORPADMIN") {
                            self.menuCountOptions.push(currData);
                        } else if (financialTxn.indexOf(data.countDTOList[j].transactionType) > -1) {
                            self.financialTxnCount(self.financialTxnCount() + count);
                            financialTxnList.push(currData);
                        } else if (nonFinancialTxn.indexOf(data.countDTOList[j].transactionType) > -1) {
                            self.nonFinancialTxnCount(self.nonFinancialTxnCount() + count);
                            nonFinancialTxnList.push(currData);
                        }

                        self.totalCountVar += count;
                    }
                }
            }

            self.totalCount(self.totalCountVar);

            self.widgetHeading(rootParams.baseModel.format(self.Nls.pendingApprovalsDetails.labels.header, {
                count: self.totalCount()
            }));

            if (!rootParams.dashboard.isDashboard() && rootParams.baseModel.small()) {
                rootParams.dashboard.headerName(self.widgetHeading());
            }

            self.handleNavBarEntries(self.currentSelection(), args);
        };

        self.fetchCount = function (args) {
            const roleType = rootParams.dashboard.appData.segment === "CORPADMIN" ? "A" : rootParams.dashboard.appData.segment === "ADMIN" ? "A" : "P",
                segment = (rootParams.dashboard && rootParams.dashboard.appData && rootParams.dashboard.appData.segment) || "ADMIN";

            return PendingApprovalModel.getCountForApproval(roleType).then(function (data) {
                return hthTransactionHelper.fetchHthState(segment).then(function (hthState) {
                    const adminMaintenanceItem = data && data.countDTOList ? data.countDTOList.find(function (item) {
                        return item.transactionType === "ADMIN_MAINTENANCE" || item.transactionType1 === "ADMIN_MAINTENANCE";
                    }) : null,
                    count = adminMaintenanceItem ? adminMaintenanceItem.pendingApproval || 0 : 0;

                    if (hthState.ready && !hthState.enabled && adminMaintenanceItem && count > 0) {
                        return PendingApprovalModel.getTransactionData("ADMIN_MAINTENANCE", roleType).then(function (detailData) {
                            if (detailData && Array.isArray(detailData.transactionDTOs)) {
                                adminMaintenanceItem.pendingApproval = hthTransactionHelper.filterTransactionList(detailData.transactionDTOs, false).length;
                            }

                            self.processCountData(data, args);
                        }, function () {
                            self.processCountData(data, args);
                        });
                    }

                    self.processCountData(data, args);
                });
            }, function () {
                self.processCountData(null, args);
            });
        };

        self.fetchCount();

        self.arrayDataSource = new oj.PagingTableDataSource(new oj.ArrayTableDataSource(self.transactionList, {
            idAttribute: "transactionId"
        }));

        self.menuSelection.subscribe(function (newValue) {
            if (!newValue) {
                return;
            }

            self.transactionListLoaded(false);
            self.loadModule(newValue.toLowerCase().replace("_pending", "").replace(/\_/g, "-"));

            if (!rootParams.baseModel.large()) {
                rootParams.dashboard.loadComponent("pending-approvals", {
                    parent: ko.mapping.toJS(self)
                }, self);

                return false;
            }

            self.refreshTable(newValue);
        });

        self.onTransactionRowClicked = function (data) {
            rootParams.dashboard.loadComponent("transaction-detail", {
                data: data
            });
        };

        let tableRequestId = 0;

        self.refreshTable = function (value) {
            const requestId = ++tableRequestId;

            self.transactionList.removeAll();

            if (rootParams.rootModel.params !== undefined && rootParams.rootModel.params.parent !== undefined) {
                self.dataSourceMapper = rootParams.rootModel.params.parent.dataSourceMapper;
            }

            const segment = (rootParams.dashboard && rootParams.dashboard.appData && rootParams.dashboard.appData.segment) || "ADMIN",
                roleType = rootParams.dashboard.appData.segment === "ADMIN" ? "A" : rootParams.dashboard.appData.segment === "CORPADMIN" ? "A" : "P";

            return PendingApprovalModel.getTransactionData(value.replace("_PENDING", "").replace(/\-/g, "_"), roleType).then(function (data) {
                return hthTransactionHelper.fetchHthState(segment).then(function (hthState) {
                    if (requestId !== tableRequestId) {
                        return;
                    }

                    const transactionDTOs = hthTransactionHelper.filterTransactionList(data && data.transactionDTOs,
                            !hthState.ready || hthState.enabled),
                        tableData = Object.assign({}, data, { transactionDTOs: transactionDTOs });

                    if (hthState.ready) {
                        self.updateTabCount(value, transactionDTOs.length);
                    }

                    ko.utils.arrayPushAll(self.transactionList, self.dataSourceMapper(tableData, value, self.Nls).map(function (listingData) {
                        if (listingData.maxApprovalDate && listingData.maxApprovalDate !== null) {
                            listingData.isInGracePeriod = true;
                        } else {
                            listingData.isInGracePeriod = false;
                        }

                        return listingData;
                    }));

                    self.transactionListLoaded(true);
                });
            }).catch(function () {
                if (requestId === tableRequestId) {
                    self.transactionListLoaded(true);
                }
            });
        };

        if (!rootParams.baseModel.large() && self.loadModule()) {
            self.refreshTable(self.loadModule().toUpperCase().replace(/\-/g, "_") + "_PENDING");
        }

        self.gracePeriodPopUpMessage = function (index) {
            $("#gracePeriodPopup_" + index).ojPopup({
                position: {
                    my: {
                        horizontal: "start",
                        vertical: "top"
                    },
                    offset: {
                        x: -50,
                        y: 5
                    },
                    at: {
                        horizontal: "start",
                        vertical: "bottom"
                    }
                }
            });

            $("#gracePeriodPopup_" + index).ojPopup("open", "#gracePeriodID_" + index);
        };

        self.gracePeriodPopUpCloseMessage = function (index) {
            $("#gracePeriodPopup_" + index).ojPopup("close", "#gracePeriodID_" + index);
        };

        self.renderCheckBox = function (context) {
            const checkBox = $(document.createElement("input")),
                label = $(document.createElement("label"));

            checkBox.attr("type", "checkbox");
            checkBox.attr("value", context.row.transactionId);
            checkBox.attr("name", "selection");
            label.attr("class", "oj-checkbox-label hide-label");
            checkBox.attr("id", context.row.transactionId + "_labelID");
            label.attr("for", context.row.transactionId + "_labelID");
            label.text(self.Nls.pendingApprovalsDetails.labels.childCheckBox);
            $(context.cellContext.parentElement).append(checkBox);
            $(context.cellContext.parentElement).append(label);
        };

        self.renderHeadCheckBox = function (context) {
            const checkBox = $(document.createElement("input")),
                label = $(document.createElement("label"));

            checkBox.attr("type", "checkbox");
            checkBox.attr("value", "selectAll");
            checkBox.attr("name", "selectionParent");
            checkBox.attr("id", "headerbox_labelID");
            label.attr("class", "oj-checkbox-label hide-label");
            label.attr("for", "headerbox_labelID");
            label.text(self.Nls.pendingApprovalsDetails.labels.headerCheckBox);
            context.headerContext.parentElement.title = self.Nls.pendingApprovalsDetails.labels.headerCheckBox;
            $(context.headerContext.parentElement.firstElementChild.firstChild).append(checkBox);
            $(context.headerContext.parentElement.firstElementChild.firstChild).append(label);
        };

        self.showModule = function (module) {
            self.menuSelection(module.id);
            rootParams.dashboard.headerName(self.widgetHeading());
        };

        self.currentSelection.subscribe(function (newValue) {
            if (rootParams.dashboard.appData.segment !== "ADMIN" && rootParams.dashboard.appData.segment !== "CORPADMIN") {
                self.menuCountOptions.removeAll();
            }

            self.handleNavBarEntries(newValue);
        });

        self.handleNavBarEntries = function (natureOfTransaction, selectedTab) {
            if (natureOfTransaction === "financialTxn") {
                ko.utils.arrayPushAll(self.menuCountOptions, financialTxnList);
            } else {
                ko.utils.arrayPushAll(self.menuCountOptions, nonFinancialTxnList);
            }

            const options = self.menuCountOptions();

            if (!options.length) {
                tableRequestId++;
                self.transactionList.removeAll();
                self.countForHeader(0);
                self.transactionListLoaded(true);

                if (rootParams.baseModel.large()) {
                    self.menuSelection("");
                    self.loadModule("");
                }

                return;
            }

            if (rootParams.baseModel.large()) {
                const selected = ko.utils.arrayFirst(options, function (option) {
                    return option.id === selectedTab;
                });

                self.menuSelection(selected ? selected.id : options[0].id);
            } else if (self.loadModule()) {
                const selected = ko.utils.arrayFirst(options, function (option) {
                    return option.id === self.loadModule().toUpperCase().replace(/\-/g, "_") + "_PENDING";
                });

                self.countForHeader(selected ? ko.utils.unwrapObservable(selected.count) : 0);
            }
        };
    };
});