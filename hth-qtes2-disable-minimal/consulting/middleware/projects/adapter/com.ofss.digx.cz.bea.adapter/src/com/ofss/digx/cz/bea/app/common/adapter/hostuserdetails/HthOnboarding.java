package com.ofss.digx.cz.bea.app.common.adapter.hostuserdetails;

import java.util.List;
import java.util.logging.Level;
import java.util.logging.Logger;

import com.ofss.digx.cz.bea.common.util.BaseUtils;
import com.ofss.digx.cz.bea.common.util.BaseUtils.BaseSessionDTO;
import com.ofss.digx.framework.determinant.DeterminantResolver;
import com.ofss.digx.infra.thread.ThreadAttribute;
import com.ofss.fc.infra.das.orm.Query;

/** Read the live BCO switches before touching any HTH tables. */
public final class HthOnboarding {
    private static final Logger LOG = Logger.getLogger(HthOnboarding.class.getName());
    private static final String CUSTOM_CONFIG_ENTITY = "com.ofss.digx.cz.bea.domain.customconfig.entity.CustomConfig";

    private HthOnboarding() { }

    public static boolean isEnabled() {
        return isEnabledForPortal(Boolean.TRUE.equals(ThreadAttribute.get("isAdmin")));
    }

    public static boolean isEnabledForPortal(boolean admin) {
        String key = admin ? "ENABLE_HTH_BM_ONBOARDING" : "ENABLE_HTH_CM_ONBOARDING";
        try {
            String determinant = DeterminantResolver.getInstance().fetchDeterminantValue(CUSTOM_CONFIG_ENTITY);
            BaseUtils sessions = BaseUtils.getInstance();
            BaseSessionDTO handle = sessions.openSession();
            try {
                // QTES2 caches ordinary CustomConfigAdapter values. Read this switch on every request.
                Query query = handle.getSession().getNamedQuery("readHthOnboardingFlagBco");
                query.setParameter("propertyId", key);
                query.setParameter("determinant", determinant == null || determinant.isEmpty() ? "OBDX_BU" : determinant);
                List<?> values = query.list();
                return values != null && values.size() == 1 && values.get(0) instanceof String
                        && "Y".equalsIgnoreCase(((String) values.get(0)).trim());
            } finally {
                sessions.closeSession(handle);
            }
        } catch (java.lang.Exception failure) {
            LOG.log(Level.WARNING, "HTH switch {0} unavailable, defaulting to off ({1})",
                    new Object[] {key, failure.getClass().getSimpleName()});
            return false;
        }
    }
}
