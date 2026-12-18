"""Isolate the BCO settings query used by the real HTH readiness helper."""

CONFIG_SOURCES = {
    'com/ofss/digx/cz/bea/common/util/BaseUtils.java': """
package com.ofss.digx.cz.bea.common.util;
import com.ofss.fc.infra.das.orm.Session;
public class BaseUtils {
    public static BaseUtils getInstance() { return new BaseUtils(); }
    public BaseSessionDTO openSession() { return new BaseSessionDTO(); }
    public void closeSession(BaseSessionDTO session) {}
    public static class BaseSessionDTO {
        public Session getSession() { return fixture.ProfileReadyConfig.session(); }
    }
}
""",
    'com/ofss/digx/framework/determinant/DeterminantResolver.java': """
package com.ofss.digx.framework.determinant;
public class DeterminantResolver {
    public static DeterminantResolver getInstance() { return new DeterminantResolver(); }
    public String fetchDeterminantValue(String entity) { return "OBDX_BU"; }
}
""",
    'fixture/ProfileReadyConfig.java': """
package fixture;

import java.lang.reflect.Proxy;
import java.util.*;
import com.ofss.digx.infra.thread.ThreadAttribute;
import com.ofss.fc.infra.das.orm.Query;
import com.ofss.fc.infra.das.orm.Session;

public final class ProfileReadyConfig {
    public static final String READY = "HTH_PROFILE_READY";
    public static final String CM = "ENABLE_HTH_CM_ONBOARDING";
    public static final String BM = "ENABLE_HTH_BM_ONBOARDING";
    public static final Map<String, String> config = new HashMap<>();
    public static final List<String> reads = new ArrayList<>();
    public static boolean fail;

    public static Session session() {
        return (Session) Proxy.newProxyInstance(Session.class.getClassLoader(), new Class<?>[]{Session.class},
            (proxy, method, args) -> {
                if (!"getNamedQuery".equals(method.getName()) || !"readHthOnboardingFlagBco".equals(args[0])) {
                    throw new AssertionError("Unexpected query in HTH visibility test");
                }
                return query();
            });
    }

    private static Query query() {
        Map<String, Object> parameters = new HashMap<>();
        return (Query) Proxy.newProxyInstance(Query.class.getClassLoader(), new Class<?>[]{Query.class},
            (proxy, method, args) -> {
                if ("setParameter".equals(method.getName())) {
                    parameters.put((String) args[0], args[1]);
                    return proxy;
                }
                if (!"list".equals(method.getName()) || !"OBDX_BU".equals(parameters.get("determinant"))) {
                    throw new AssertionError("Unexpected BCO readiness lookup");
                }
                String key = (String) parameters.get("propertyId");
                if (!READY.equals(key) && !(Boolean.TRUE.equals(ThreadAttribute.get("isAdmin")) ? BM : CM).equals(key)) {
                    throw new AssertionError("Unexpected portal setting " + key);
                }
                reads.add(key);
                if (fail) { throw new IllegalStateException("Simulated configuration failure"); }
                String value = config.get(key);
                return value == null ? Collections.emptyList() : Collections.singletonList(value);
            });
    }

    public static boolean readForCurrentPortal() {
        return reads.equals(Arrays.asList(READY, Boolean.TRUE.equals(ThreadAttribute.get("isAdmin")) ? BM : CM));
    }
}
""",
}
