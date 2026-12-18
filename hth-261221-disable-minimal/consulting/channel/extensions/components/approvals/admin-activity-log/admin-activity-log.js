define([
    "ojs/ojcore",
    "knockout",
    "./model",
    "jquery",
    "ojL10n!extensions/resources/nls/activity-log",
    "extensions/framework/js/utils/hth-transaction-helper",
    "ojs/ojtable",
    "ojs/ojpagingcontrol",
    "ojs/ojpagingtabledatasource",
    "ojs/ojarraytabledatasource",
    "framework/elements/api/date-time/loader"
], function (oj, ko, activityLogModel, $, resourceBundle, hthTransactionHelper) {
    "use strict";

    return function (rootParams) {
        const self = this;

        ko.utils.extend(self, rootParams.rootModel);
        self.Nls = resourceBundle;
        self.countForHeader = rootParams.rootModel.params ? rootParams.rootModel.params.countForHeader : "";
        rootParams.baseModel.registerElement("action-widget");
        rootParams.baseModel.registerComponent("transaction-detail", "admin-approvals");
        self.transactionListLoaded = ko.observable(false);

        if (!rootParams.baseModel.large()) {
            rootParams.rootModel.view = rootParams.rootModel.params.view;
        }

        let transactionList;

        if (rootParams.dashboard.isDashboard() === false) {
            rootParams.dashboard.headerName(self.Nls.activityLogDetails.labels.ADMIN_MAINTENANCE);
        }

        activityLogModel.getTransactionList(rootParams.rootModel.view, self.fromDate && self.fromDate(), self.toDate && self.toDate(), rootParams.dashboard.appData.segment === "ADMIN" ? "A" : rootParams.dashboard.appData.segment === "CORPADMIN" ? "A" : "P").done(function (data) {
            const segment = (rootParams.dashboard && rootParams.dashboard.appData && rootParams.dashboard.appData.segment) || "ADMIN";

            hthTransactionHelper.fetchHthState(segment).then(function (hthState) {
                transactionList = data && data.transactionDTOs ? data.transactionDTOs.slice() : [];

                transactionList = transactionList.sort((a, b) => {
                    const dateA = new Date(a.lastUpdatedDate).getTime(),
                        dateB = new Date(b.lastUpdatedDate).getTime();

                    return dateA < dateB ? 1 : -1;
                });

                for(let index = 0; index < transactionList.length; index++){
                    if (transactionList[index].transactionName === "MRCH_N_CME" || transactionList[index].transactionName === "MRCH_N_UME" || transactionList[index].transactionName === "MRCH_N_DME") {

                        if (transactionList[index].dictionaryArray && transactionList[index].dictionaryArray.length && transactionList[index].dictionaryArray[0].nameValuePairDTOArray && transactionList[index].dictionaryArray[0].nameValuePairDTOArray.length) {
                            const merchantName = transactionList[index].dictionaryArray[0].nameValuePairDTOArray.filter(e => e.name === "merchantName");

                            if (merchantName[0]) {
                                transactionList[index].partyName = {
                                    fullName : merchantName[0].value
                                };
                            }
                        }

                    }

                    if (transactionList[index].transactionName === "MRCH_N_CMEM" || transactionList[index].transactionName === "MRCH_N_UMEM" || transactionList[index].transactionName === "MRCH_N_DMEM") {

                        if (transactionList[index].dictionaryArray && transactionList[index].dictionaryArray.length && transactionList[index].dictionaryArray[0].nameValuePairDTOArray && transactionList[index].dictionaryArray[0].nameValuePairDTOArray.length) {
                            const merchantName = transactionList[index].dictionaryArray[0].nameValuePairDTOArray.filter(e => e.name === "merchantName");

                            if (merchantName[0]) {
                                transactionList[index].partyName = {
                                    fullName : merchantName[0].value
                                };
                            }
                        }

                    }

                    if (transactionList[index].transactionName === "MRCH_N_CMU" || transactionList[index].transactionName === "MRCH_N_EMU" || transactionList[index].transactionName === "MRCH_N_DMU" || transactionList[index].transactionName === "MRCH_N_LDMU" || transactionList[index].transactionName === "MRCH_N_LDMC") {

                        if (transactionList[index].dictionaryArray && transactionList[index].dictionaryArray.length && transactionList[index].dictionaryArray[0].nameValuePairDTOArray && transactionList[index].dictionaryArray[0].nameValuePairDTOArray.length) {
                            const merchantName = transactionList[index].dictionaryArray[0].nameValuePairDTOArray.filter(e => e.name === "merchantName");

                            if (merchantName[0]) {
                                transactionList[index].partyName = {
                                    fullName : merchantName[0].value
                                };
                            }
                        }
                    }

                    if (transactionList[index].transactionName === "MT_N_CFM" || transactionList[index].transactionName === "MT_N_DFM" || transactionList[index].transactionName === "MT_N_EFM") {

                        if (transactionList[index].transactionSnapshot && transactionList[index].transactionSnapshot.companyName) {
                            const companyName = transactionList[index].transactionSnapshot.companyName;

                                transactionList[index].partyName = {
                                    fullName : companyName
                                };
                        }
                    }
                }

                transactionList = $.map(transactionList, function (transaction) {
                    transaction.description = transaction.taskDTO.name;
                    transaction.noOfApprovalSteps = transaction.approvalDetails.countOfApprovals;
                    transaction.processingStatus = transaction.approvalDetails.status === "EXPIRED" ? "E" : transaction.approvalDetails.status === "MODIFICATION_REQUESTED" ? "MR" : transaction.processingDetails.status;
                    transaction.status = self.Nls.activityLogDetails.status[transaction.approvalDetails.status];
                    transaction.type = transaction.taskDTO.name;

                    transaction.initiatedBy = rootParams.baseModel.format(self.Nls.activityLogDetails.labels.createdBy, {
                        FName: transaction.createdByDetails.firstName,
                        LName: transaction.createdByDetails.lastName
                    });

                    return transaction;
                });

                transactionList = hthTransactionHelper.filterTransactionList(transactionList, !hthState.ready || hthState.enabled);

                const updateTabCount = rootParams.updateTabCount ||
                    (rootParams.rootModel && rootParams.rootModel.updateTabCount) ||
                    (rootParams.rootModel && rootParams.rootModel.params && rootParams.rootModel.params.updateTabCount);

                if (hthState.ready && typeof updateTabCount === "function") {
                    const tabKey = self.view === "approved" ? "APPROVED_ADMIN_MAINTENANCE" : "ADMIN_MAINTENANCE";

                    updateTabCount(tabKey, (transactionList || []).length);
                }

                if (self.countForHeader && ko.isObservable(self.countForHeader)) {
                    self.countForHeader((transactionList || []).length);
                }

                self.arrayDataSource = new oj.ArrayTableDataSource(transactionList || [], { idAttribute: "status" });
                self.paginationDataSource = new oj.PagingTableDataSource(self.arrayDataSource);

                self.transactionListLoaded(true);
            });
        }).fail(function () {
            self.transactionListLoaded(true);
        });
    };
});