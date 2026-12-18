define(["baseService"], function (BaseService) {
    "use strict";

    const baseService = BaseService.getInstance(),
        onboardingTasks = new Set([
            "MT_N_CUS_HTH", "MT_N_UUS_HTH", "MT_N_RUS_HTH",
            "UAT_N_HUA_NEW", "UAT_N_HUA_EDT", "UAT_N_HUA_DEL",
            "UAT_N_HAP_GEN", "UAT_N_HAP_REGEN", "UAT_N_HAP_RVL",
            "CM_N_HAP_SETUP", "CM_N_HAP_RESET", "PP_N_HTH_CERT_UPL",
            "PP_N_HTH_ENB", "PP_N_HTH_EDT", "PP_N_HTH_DIS"
        ]),
        /**
         * Helper module to manage HTH feature toggle queries, transaction identification, and list filtering.
         *
         * @class HthTransactionHelper
         */
        HthTransactionHelper = function () {
            /**
             * Checks if an object or sub-object contains HTH channel user type indicators.
             *
             * @private
             * @param {Object|string} target - The object or stringified JSON to check.
             * @param {number} [depth=0] - Current recursion depth limit.
             * @returns {boolean} True if HTH indicators are found.
             */
            function checkUserChannelType(target, depth) {
                if (!target || (depth && depth > 5)) {
                    return false;
                }

                let obj = target;

                if (typeof target === "string") {
                    try {
                        obj = JSON.parse(target);
                    } catch (e) {
                        return false;
                    }
                }

                if (typeof obj !== "object" || obj === null) {
                    return false;
                }

                const currentDepth = depth || 0;

                // 1. Direct property checks
                if (
                    obj.userChannelType === "HTH" ||
                    obj.channelUserType === "HTH"
                ) {
                    return true;
                }

                if (
                    (obj.name === "userChannelType" ||
                        obj.genericName === "userChannelType" ||
                        obj.name === "channelUserType" ||
                        obj.genericName === "channelUserType") &&
                    obj.value === "HTH"
                ) {
                    return true;
                }

                if (
                    typeof obj.hthApiPasswordCodeId === "string" &&
                    obj.hthApiPasswordCodeId.trim().length > 0
                ) {
                    return true;
                }

                if (obj.hthApiPasswordCodeId && typeof obj.hthApiPasswordCodeId === "object") {
                    if (obj.hthApiPasswordCodeId.value || obj.hthApiPasswordCodeId.displayValue) {
                        return true;
                    }
                }

                // 2. Array checks
                if (Array.isArray(obj)) {
                    for (let i = 0; i < obj.length; i++) {
                        if (checkUserChannelType(obj[i], currentDepth + 1)) {
                            return true;
                        }
                    }

                    return false;
                }

                // 3. Known nested objects & dictionaryArray
                if (obj.dictionaryArray && Array.isArray(obj.dictionaryArray)) {
                    for (let j = 0; j < obj.dictionaryArray.length; j++) {
                        if (checkUserChannelType(obj.dictionaryArray[j], currentDepth + 1)) {
                            return true;
                        }
                    }
                }

                if (obj.nameValuePairDTOArray && Array.isArray(obj.nameValuePairDTOArray)) {
                    for (let k = 0; k < obj.nameValuePairDTOArray.length; k++) {
                        if (checkUserChannelType(obj.nameValuePairDTOArray[k], currentDepth + 1)) {
                            return true;
                        }
                    }
                }

                if (obj.userDTO && checkUserChannelType(obj.userDTO, currentDepth + 1)) {
                    return true;
                }

                if (obj.user && checkUserChannelType(obj.user, currentDepth + 1)) {
                    return true;
                }

                if (obj.transactionDTO && checkUserChannelType(obj.transactionDTO, currentDepth + 1)) {
                    return true;
                }

                if (obj.payload && checkUserChannelType(obj.payload, currentDepth + 1)) {
                    return true;
                }

                if (obj.details && checkUserChannelType(obj.details, currentDepth + 1)) {
                    return true;
                }

                if (obj.params && checkUserChannelType(obj.params, currentDepth + 1)) {
                    return true;
                }

                if (obj.transactionSnapshot && checkUserChannelType(obj.transactionSnapshot, currentDepth + 1)) {
                    return true;
                }

                return false;
            }

            function readFlag(propertyId) {
                const options = {
                    url: "customconfigurations/listwithsearchtext?summaryText=" + propertyId + "&locale=en",
                    version: "cz/v1",
                    showMessage: false
                };

                return Promise.resolve().then(function () {
                    return baseService.fetch(options);
                }).then(function (data) {
                    const entries = data && Array.isArray(data.listCustomConfigDTO) ? data.listCustomConfigDTO : [],
                        matches = entries.filter(function (entry) {
                            return entry && entry.propertyId === propertyId;
                        });

                    return matches.length === 1 && typeof matches[0].propertyValue === "string" &&
                        matches[0].propertyValue.trim().toUpperCase() === "Y";
                });
            }

            this.fetchHthState = function (segment) {
                const toggleKey = segment === "ADMIN" || segment === "ENABLE_HTH_BM_ONBOARDING"
                    ? "ENABLE_HTH_BM_ONBOARDING" : "ENABLE_HTH_CM_ONBOARDING";

                return readFlag("HTH_PROFILE_READY").then(function (ready) {
                    if (!ready) {
                        return {
                            ready: false,
                            enabled: false
                        };
                    }

                    return readFlag(toggleKey).then(function (enabled) {
                        return {
                            ready: true,
                            enabled: enabled
                        };
                    }, function () {
                        return {
                            ready: true,
                            enabled: false
                        };
                    });
                }, function () {
                    return {
                        ready: false,
                        enabled: false
                    };
                });
            };

            this.fetchHthToggle = function (segment) {
                return this.fetchHthState(segment).then(function (state) {
                    return state.enabled;
                });
            };

            /**
             * Determines whether a given transaction record belongs to HTH.
             *
             * @param {Object} transaction - The transaction object to inspect.
             * @returns {boolean} True if the transaction is HTH-related, false otherwise.
             */
            this.isHthTransaction = function (transaction) {
                if (!transaction || typeof transaction !== "object") {
                    return false;
                }

                const task = transaction.taskDTO || {},
                    taskCodes = [transaction.transactionName, transaction.taskCode, transaction.taskId, task.id, task.taskCode]
                        .filter(function (code) {
                            return typeof code === "string" && code.trim().length > 0;
                        }).map(function (code) {
                            return code.trim().toUpperCase();
                        });

                // The released INQ01 inquiry is independent of HTH onboarding.
                if (taskCodes.indexOf("INQ01") !== -1) {
                    return false;
                }

                if (taskCodes.some(function (code) {
                    return onboardingTasks.has(code);
                })) {
                    return true;
                }

                // Only shared user create/update tasks use the submitted user's channel.
                if (taskCodes.length && taskCodes.indexOf("MT_N_CUS") === -1 && taskCodes.indexOf("MT_N_UUS") === -1) {
                    return false;
                }

                // 2. User management / maintenance channel type check
                if (
                    checkUserChannelType(transaction) ||
                    transaction.userChannelType === "HTH" ||
                    transaction.channelUserType === "HTH" ||
                    (typeof transaction.hthApiPasswordCodeId === "string" && transaction.hthApiPasswordCodeId.trim().length > 0) ||
                    checkUserChannelType(transaction.dictionaryArray) ||
                    checkUserChannelType(transaction.nameValuePairDTOArray) ||
                    checkUserChannelType(transaction.transactionSnapshot) ||
                    checkUserChannelType(transaction.params) ||
                    checkUserChannelType(transaction.details) ||
                    checkUserChannelType(transaction.transactionDTO) ||
                    checkUserChannelType(transaction.payload) ||
                    checkUserChannelType(transaction.userDTO) ||
                    checkUserChannelType(transaction.user)
                ) {
                    return true;
                }

                return false;
            };

            /**
             * Filters out HTH records from a transaction list when HTH is disabled.
             *
             * @param {Array} list - The original list of transactions.
             * @param {boolean} isHthEnabled - The HTH feature toggle state.
             * @returns {Array} Filtered list or original list if HTH is enabled.
             */
            this.filterTransactionList = function (list, isHthEnabled) {
                if (!Array.isArray(list)) {
                    return [];
                }

                if (isHthEnabled === true) {
                    return list;
                }

                const self = this;

                return list.filter(function (item) {
                    return !self.isHthTransaction(item);
                });
            };
        };

    return new HthTransactionHelper();
});
