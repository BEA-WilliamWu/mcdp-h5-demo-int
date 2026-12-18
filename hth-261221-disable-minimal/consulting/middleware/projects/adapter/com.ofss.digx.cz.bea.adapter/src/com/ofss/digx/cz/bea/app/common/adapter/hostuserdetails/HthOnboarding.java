package com.ofss.digx.cz.bea.app.common.adapter.hostuserdetails;

import java.util.List;
import java.util.logging.Level;
import java.util.logging.Logger;

import com.ofss.digx.cz.bea.common.util.BaseUtils;
import com.ofss.digx.cz.bea.common.util.BaseUtils.BaseSessionDTO;
import com.ofss.digx.framework.determinant.DeterminantResolver;
import com.ofss.digx.infra.thread.ThreadAttribute;
import com.ofss.fc.infra.das.orm.Query;
import com.ofss.fc.infra.das.orm.Session;

/** Read the live BCO switches before touching any HTH tables. */
public final class HthOnboarding {
    private static final Logger LOG = Logger.getLogger(HthOnboarding.class.getName());
    private static final String CUSTOM_CONFIG_ENTITY = "com.ofss.digx.cz.bea.domain.customconfig.entity.CustomConfig";
    private static final String PROFILE_READY = "HTH_PROFILE_READY";

    public enum State {
        NOT_INSTALLED, DISABLED, ENABLED
    }

    private HthOnboarding() { }

    public static boolean isEnabled() {
        return isEnabledForPortal(Boolean.TRUE.equals(ThreadAttribute.get("isAdmin")));
    }

    public static boolean isEnabledForPortal(boolean admin) {
        try {
            BaseUtils sessions = BaseUtils.getInstance();
            BaseSessionDTO handle = sessions.openSession();
            try {
                return stateForPortal(handle.getSession(), admin) == State.ENABLED;
            } finally {
                sessions.closeSession(handle);
            }
        } catch (RuntimeException failure) {
            LOG.log(Level.WARNING, "Unable to read HTH onboarding configuration", failure);
            return false;
        }
    }

    public static State state(Session session) {
        return stateForPortal(session, Boolean.TRUE.equals(ThreadAttribute.get("isAdmin")));
    }

    private static State stateForPortal(Session session, boolean admin) {
        String determinant = DeterminantResolver.getInstance().fetchDeterminantValue(CUSTOM_CONFIG_ENTITY);
        if (determinant == null || determinant.isEmpty()) {
            determinant = "OBDX_BU";
        }

        String readiness;
        try {
            readiness = readFlag(session, PROFILE_READY, determinant);
        } catch (RuntimeException failure) {
            throw new IllegalStateException("Unable to read DayOneConfig " + PROFILE_READY, failure);
        }
        if ("N".equalsIgnoreCase(readiness)) {
            return State.NOT_INSTALLED;
        }
        if (!"Y".equalsIgnoreCase(readiness)) {
            throw new IllegalStateException("DayOneConfig " + PROFILE_READY + " must have exactly one Y or N value when present");
        }

        String key = admin ? "ENABLE_HTH_BM_ONBOARDING" : "ENABLE_HTH_CM_ONBOARDING";
        try {
            return "Y".equalsIgnoreCase(readFlag(session, key, determinant)) ? State.ENABLED : State.DISABLED;
        } catch (RuntimeException failure) {
            LOG.log(Level.WARNING, "HTH switch {0} unavailable, defaulting to off ({1})",
                    new Object[] {key, failure.getClass().getSimpleName()});
            return State.DISABLED;
        }
    }

    private static String readFlag(Session session, String propertyId, String determinant) {
        // Read live flag values from the BCO data source.
        Query query = session.getNamedQuery("readHthOnboardingFlagBco");
        query.setParameter("propertyId", propertyId);
        query.setParameter("determinant", determinant);
        List<?> values = query.list();
        if (values != null && values.isEmpty()) {
            return "N";
        }
        return values != null && values.size() == 1 && values.get(0) instanceof String
                ? ((String) values.get(0)).trim() : null;
    }
}
