package com.ofss.digx.cz.bea.app.common.helper;

import com.ofss.digx.cz.bea.app.common.adapter.hostuserdetails.HthOnboarding;
import java.util.ArrayList;
import java.util.Arrays;
import java.util.HashSet;
import java.util.List;
import java.util.Set;

import com.ofss.fc.framework.domain.common.dto.DataTransferObject;
import com.ofss.fc.framework.domain.common.dto.Dictionary;
import com.ofss.fc.framework.domain.common.dto.NameValuePairDTO;

/** Request-scoped visibility of HTH onboarding choices and marked list results. */
public final class HthAuditTaskVisibility {
    // Explicit IDs: never filter by translated labels or a general HTH prefix.
    // In particular, released Inquiry and shared BCO tasks must remain visible.
    private static final Set<String> CM_TASKS = new HashSet<String>(Arrays.asList(
            "MT_N_CUS_HTH", "MT_N_UUS_HTH", "MT_N_RUS_HTH",
            "UAT_N_HUA_NEW", "UAT_N_HUA_EDT", "UAT_N_HUA_DEL",
            "UAT_N_HAP_GEN", "UAT_N_HAP_REGEN", "UAT_N_HAP_RVL",
            "CM_N_HAP_SETUP", "CM_N_HAP_RESET", "PP_N_HTH_CERT_UPL"));
    private static final Set<String> BM_TASKS = new HashSet<String>(Arrays.asList(
            "PP_N_HTH_ENB", "PP_N_HTH_EDT", "PP_N_HTH_DIS"));
    private Boolean onboardingEnabled;

    public boolean isVisible(String taskId) {
        return !(CM_TASKS.contains(taskId) || BM_TASKS.contains(taskId)) || isOnboardingEnabled();
    }

    /** Apply after channel enrichment; leave counts and the source list untouched. */
    public <T extends DataTransferObject> List<T> filterByUserChannel(List<T> rows) {
        if (rows == null) {
            return null;
        }
        List<T> visible = new ArrayList<T>(rows.size());
        for (T row : rows) {
            if (!isHthChannel(row) || isOnboardingEnabled()) {
                visible.add(row);
            }
        }
        return visible;
    }

    private boolean isHthChannel(DataTransferObject row) {
        Dictionary[] dictionaries = row == null ? null : row.getDictionaryArray();
        // The list enrichers own the channel marker in the first dictionary only.
        if (dictionaries == null || dictionaries.length == 0 || dictionaries[0] == null) {
            return false;
        }
        NameValuePairDTO[] pairs = dictionaries[0].getNameValuePairDTOArray();
        if (pairs != null) {
            for (NameValuePairDTO pair : pairs) {
                if (pair != null && ("userChannelType".equals(pair.getGenericName())
                        || "userChannelType".equals(pair.getName())) && "HTH".equals(pair.getValue())) {
                    return true;
                }
            }
        }
        return false;
    }

    private boolean isOnboardingEnabled() {
        // The calling portal, not the task origin or acting user's role, selects the toggle.
        if (onboardingEnabled == null) {
            onboardingEnabled = HthOnboarding.isEnabled();
        }
        return onboardingEnabled.booleanValue();
    }
}
