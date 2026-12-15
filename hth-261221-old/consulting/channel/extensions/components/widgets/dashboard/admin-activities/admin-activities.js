define([
    "knockout",
    "ojL10n!resources/nls/admin-activity",
    "load!./admin-activities.json",
    "load!./corporate-admin-activities.json",
    "ojs/ojinputtext",
    "ojs/ojpopup"
], function(ko, resourceBundle, AdminOptions, CorpAdminOptions) {
    "use strict";

    return function(rootParams) {
        const self = this;

        self.nls = resourceBundle;
        rootParams.baseModel.registerElement("action-widget");
        self.details = ko.observableArray();

        const rawModules = (rootParams.dashboard.appData.segment === "ADMIN" ? AdminOptions : CorpAdminOptions).module,
            filteredModules = [],
            rowFirstList = [];
        let maxRows = 0;

        rawModules.forEach(function(element) {
            const transactionDetails = rootParams.baseModel.isDashboardBuilderContext() ? element.transactionDetails : rootParams.baseModel.filterAuthorisedComponents(element.transactionDetails, "component");

            if (transactionDetails && transactionDetails.length) {
                filteredModules.push(transactionDetails);

                if (transactionDetails.length > maxRows) {
                    maxRows = transactionDetails.length;
                }
            }
        });

        for (let r = 0; r < maxRows; r++) {
            filteredModules.forEach(function(col) {
                if (col[r]) {
                    rowFirstList.push(col[r]);
                }
            });
        }

        self.details(rowFirstList);

        self.loadPage = function(data) {

            if (data.class === "transaction") {
                rootParams.baseModel.registerTransaction(data.component, data.module);
            } else {
                rootParams.baseModel.registerComponent(data.component, data.module);
            }

            if (data.componentType === "flow") {
                rootParams.baseModel.registerComponent(data.component, data.module);

                rootParams.dashboard.loadComponent("flow", {
                    flowName: data.component,
                    flowStartIndex: 0
                });
            } else {
                rootParams.dashboard.loadComponent(data.component, {
                    type: data.type
                });
            }
        };
    };
});