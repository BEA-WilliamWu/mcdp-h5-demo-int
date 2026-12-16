package com.ofss.digx.cz.bea.app.common.adapter.hostuserdetails;

import java.util.logging.Level;
import java.util.logging.Logger;

import com.ofss.digx.app.adapter.AdapterFactoryConfigurator;
import com.ofss.digx.app.adapter.IAdapterFactory;
import com.ofss.digx.cz.bea.common.constants.CommonAdapterConstants;
import com.ofss.digx.cz.bea.common.constants.CommonAdapterFactoryConstants;
import com.ofss.digx.infra.thread.ThreadAttribute;

/** Read the BCO portal switches before touching onboarding adapters or tables. */
public final class HthOnboarding {
    private static final Logger LOG = Logger.getLogger(HthOnboarding.class.getName());

    private HthOnboarding() { }

    public static boolean isEnabled() {
        return isEnabledForPortal(Boolean.TRUE.equals(ThreadAttribute.get("isAdmin")));
    }

    public static boolean isEnabledForPortal(boolean admin) {
        String key = admin ? "ENABLE_HTH_BM_ONBOARDING" : "ENABLE_HTH_CM_ONBOARDING";
        try {
            IAdapterFactory factory = AdapterFactoryConfigurator.getInstance()
                    .getAdapterFactory(CommonAdapterFactoryConstants.HOSTUSER_DETAILS_ADAPTER_FACTORY);
            IHostUserDetailsInvocationAdapter adapter = (IHostUserDetailsInvocationAdapter)
                    factory.getAdapter(CommonAdapterConstants.HOST_USERDETAILS_INVOCATION_ADAPTER);
            String value = adapter.getCustomConfigUtilValue(key, "N");
            return value != null && "Y".equalsIgnoreCase(value.trim());
        } catch (java.lang.Exception failure) {
            LOG.log(Level.WARNING, "HTH switch {0} unavailable, defaulting to off ({1})",
                    new Object[] {key, failure.getClass().getSimpleName()});
            return false;
        }
    }
}
