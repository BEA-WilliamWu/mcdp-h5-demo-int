-- Register notification events, message templates, recipient routes and attribute bindings.

-- BM enable, disable and edit notifications
INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HostToHostManagement.submit','HTH company submit notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_SERVICE_SUBMIT_SUCCESS','HTH company submit notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','HTH company submit notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','N',NULL,'0','N','1','HTH company submit notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_ENABLE_EMAIL_en','EMAIL','HTH1288_ENABLE_EMAIL_en','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_ENABLE_SMS_en','SMS','HTH1288_ENABLE_SMS_en','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('Your company''s BEA H2H API service has been activated. Please complete the required setup and configuration in accordance with the Bank''s setup guidance. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_ENABLE_EMAIL_zh-hant','EMAIL','HTH1288_ENABLE_EMAIL_zh-hant','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_ENABLE_SMS_zh-hant','SMS','HTH1288_ENABLE_SMS_zh-hant','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務已啟用。請根據本行提供的設定指引完成所需設定及配置程序。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_ENABLE_EMAIL_zh-hans-cn','EMAIL','HTH1288_ENABLE_EMAIL_zh-hans-cn','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been activated for your company.</p><p>Please complete the remaining setup and configuration activities in accordance with the Bank''s setup guidance before using the H2H API service.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已啟用。</p><p>請根據本行提供的設定指引完成所需設定及配置程序，方可使用H2H API服務。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Activated 東亞企業網上銀行：H2H API服務已啟用'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_ENABLE_SMS_zh-hans-cn','SMS','HTH1288_ENABLE_SMS_zh-hans-cn','HTH_API_SERVICE_SUBMIT_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务已启用。请根据本行提供的设置指引完成所需设置及配置程序。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.submit','HTH_API_SERVICE_SUBMIT_SUCCESS','A','HTH1288_ENABLE_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HostToHostManagement.disable','HTH company disable notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_SERVICE_DISABLE_SUCCESS','HTH company disable notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','HTH company disable notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','N',NULL,'0','N','1','HTH company disable notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_DISABLE_EMAIL_en','EMAIL','HTH1288_DISABLE_EMAIL_en','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_DISABLE_SMS_en','SMS','HTH1288_DISABLE_SMS_en','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('Your company''s BEA H2H API service has been deactivated. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_DISABLE_EMAIL_zh-hant','EMAIL','HTH1288_DISABLE_EMAIL_zh-hant','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_DISABLE_SMS_zh-hant','SMS','HTH1288_DISABLE_SMS_zh-hant','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務已停用。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_DISABLE_EMAIL_zh-hans-cn','EMAIL','HTH1288_DISABLE_EMAIL_zh-hans-cn','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service has been deactivated for your company.</p><p>Your company will no longer be able to access or use H2H API services. Should your company wish to resume H2H API services in the future, please contact your Relationship Manager or the Bank for assistance.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務已停用。</p><p>貴公司將不能再使用H2H API服務。如貴公司日後需要重新啟用H2H API服務，請聯絡客戶經理或本行辦理相關手續。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Deactivated 東亞企業網上銀行：H2H API服務已停用'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_DISABLE_SMS_zh-hans-cn','SMS','HTH1288_DISABLE_SMS_zh-hans-cn','HTH_API_SERVICE_DISABLE_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务已停用。详情请参阅电邮。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.disable','HTH_API_SERVICE_DISABLE_SUCCESS','A','HTH1288_DISABLE_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HostToHostManagement.edit','HTH company edit notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_SERVICE_EDIT_SUCCESS','HTH company edit notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','HTH company edit notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','N',NULL,'0','N','1','HTH company edit notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_EDIT_EMAIL_en','EMAIL','HTH1288_EDIT_EMAIL_en','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_EDIT_SMS_en','SMS','HTH1288_EDIT_SMS_en','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('Your company''s BEA H2H API service configuration has been updated. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_EDIT_EMAIL_zh-hant','EMAIL','HTH1288_EDIT_EMAIL_zh-hant','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_zh-hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_EDIT_SMS_zh-hant','SMS','HTH1288_EDIT_SMS_zh-hant','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('貴公司的東亞銀行H2H API服務設定已更新。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_zh-hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_EDIT_EMAIL_zh-hans-cn','EMAIL','HTH1288_EDIT_EMAIL_zh-hans-cn','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p>Please be informed that H2H API service configuration for your company has been updated.</p><p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p>Yours faithfully,</p><p>The Bank of East Asia, Limited</p><p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p>This is a system-generated email. Please do not reply to this email or via any hyperlinks in the message.</p><p>尊貴的客戶：</p><p>現特函通知，貴公司的H2H API服務設定已更新。</p><p>如有查詢，請於辦公時間內致電本行商戶服務熱線：(852) 2211 1056。</p><p>謹啟</p><p>東亞銀行有限公司</p><p>中英文本文義如有歧異，概以英文本為準。</p><p>此乃電腦系統發出之電郵，請勿回覆此電郵或電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online: H2H API Service Configuration Updated 東亞企業網上銀行：H2H API服務設定已更新'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_EMAIL_zh-hans-cn','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH1288_EDIT_SMS_zh-hans-cn','SMS','HTH1288_EDIT_SMS_zh-hans-cn','HTH_API_SERVICE_EDIT_SUCCESS',TO_CLOB('贵公司的东亚银行H2H API服务设置已更新。如欲了解更多详情，请登录你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostManagement.edit','HTH_API_SERVICE_EDIT_SUCCESS','A','HTH1288_EDIT_SMS_zh-hans-cn','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-hans-cn',NULL,'NA',0,NULL,'USER');

-- Password setup and reset notifications
INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HostToHostApiPassword.setup','HTH API Password setup user notification','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_PASSWORD_SETUP_SUCCESS','HTH API Password setup user notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','HTH API Password setup user notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','N',NULL,'0','N','1','HTH API Password setup user notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_SETUP_USER_EMAIL_en','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_en','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_SETUP_USER_SMS_en','SMS','HTH_API_PWD_SETUP_USER_SMS_en','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('Your company has successfully set up a BEA H2H API password. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_SETUP_USER_SMS_zh-Hant','SMS','HTH_API_PWD_SETUP_USER_SMS_zh-Hant','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('貴公司已成功設定東亞銀行H2H API密碼。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_zh-Hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p>  <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','SMS','HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','HTH_API_PASSWORD_SETUP_SUCCESS',TO_CLOB('贵公司已成功设置东亚银行H2H API密码。如欲了解更多详情，请登陆你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.setup','HTH_API_PASSWORD_SETUP_SUCCESS','A','HTH_API_PWD_SETUP_USER_SMS_zh-Hans-CN','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HostToHostApiPassword.reset','HTH API Password reset user notification','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_PASSWORD_RESET_SUCCESS','HTH API Password reset user notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','HTH API Password reset user notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','N',NULL,'0','N','1','HTH API Password reset user notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_RESET_USER_EMAIL_en','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_en','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_RESET_USER_SMS_en','SMS','HTH_API_PWD_RESET_USER_SMS_en','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('Your company has successfully set up a BEA H2H API password. For details, please log into your account or call (852) 2211 1321.'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_en','SMS','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_RESET_USER_SMS_zh-Hant','SMS','HTH_API_PWD_RESET_USER_SMS_zh-Hant','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('貴公司已成功設定東亞銀行H2H API密碼。如欲了解更多詳情，請登入你的賬戶或致電(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_zh-Hant','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. Please be informed that you have successfully set up your H2H API Password via H2H API Password Setup Code.</p><p> </p> <p>You may now access H2H API services using this password. Please keep your password secure and only share it with authorized personnel who require access.</p><p> </p> <p>For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p>Yours faithfully,</p><p> </p> <p>The Bank of East Asia, Limited</p><p> </p> <p>If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail.</p><p> </p>  <p>This is a system-generated email – please do not reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p>尊貴的客戶：</p><p> </p> <p>現特函通知，您已透過H2H API密碼設定碼成功設定東亞銀行H2H API密碼。您現可使用該密碼使用H2H API服務。請妥善保管您的密碼，並僅與獲授權使用有關服務的人員分享。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Success 東亞企業網上銀行：銀企直連密碼設定成功'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','SMS','HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','HTH_API_PASSWORD_RESET_SUCCESS',TO_CLOB('贵公司已成功设置东亚银行H2H API密码。如欲了解更多详情，请登陆你的账户或致电(852) 2211 1321。'),USER,SYSDATE,USER,SYSDATE,1,'A',NULL,'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.reset','HTH_API_PASSWORD_RESET_SUCCESS','A','HTH_API_PWD_RESET_USER_SMS_zh-Hans-CN','SMS','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');

-- Code approval emails (24 hours after approval)
INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HostToHostApiPassword.activateOnUserApproval','HTH API Password Code approval USER email','PC',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','HTH API Password Code approval USER email',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','HTH API Password Code approval USER email','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','N',NULL,'0','N','1','HTH API Password Code approval USER email',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_CODE_USER_EMAIL_en','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_en','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_USER_EMAIL_EVENT','A','HTH_API_PWD_CODE_USER_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH API Password Code approval COMPANY email',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','HTH API Password Code approval COMPANY email','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','N',NULL,'0','N','1','HTH API Password Code approval COMPANY email',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_CODE_COMPANY_EMAIL_en','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_en','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_en','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','en',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hant','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hant',NULL,'NA',0,NULL,'USER');

INSERT INTO DIGX_EP_MSG_TMPL_B
 (COD_TMPL_ID,DESTINATION_TYPE,MSG_TMPL_NAME,MSG_TMPL_DESC,TXT_MSG_TMPL,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,TXT_SUBJECT_TMPL,DOMAIN_OBJECT_EXTN,DETERMINANT_VALUE)
 VALUES ('HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','EMAIL','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT',TO_CLOB('<p>Dear Valued Customer,</p><p> </p> <p>Thank you for choosing BEA. You can now set up your BEA H2H API password by following the steps below:</p><p> </p> <p> 1. Visit the Bank''s website.</p><p> </p> <p> 2. Select "Hong Kong - BEA Corporate Online".</p><p> </p> <p> 3. Log in to BEA Corporate Online using your User ID and Password.</p><p> </p> <p> 4. Click "Set Up H2H API Password" from the pop-up reminder, or click "Profile" at the top right corner and select "H2H API Password".</p><p> </p> <p> 5. Enter "New Password", "Confirm New Password" and the 6-digit "H2H API Password Setup Code" provided by an Authorised Signer or System Administrator for verification.</p><p> </p> <p> Please note that the H2H API Password Setup Code is valid for 24 hours after approval.</p><p> </p> <p> For enquiries, please call our Merchant Services Hotline on (852) 2211 1056 during office hours.</p><p> </p> <p>=======================================================================</p><p> </p> <p> Yours faithfully,</p><p> </p> <p> The Bank of East Asia, Limited</p><p> </p> <p> If there are any discrepancies between the English and Chinese versions of this email, the English version shall apply and prevail. This is a system-generated email – please do not  reply to this email or via any hyperlinks in the message.</p><p> </p> <p>=======================================================================</p><p> </p> <p> 尊貴的客戶：</p><p> </p> <p> 感謝選用東亞銀行。閣下現可按照以下步驟設定東亞銀行H2H API密碼：</p><p> </p> <p> 1. 瀏覽本行網站。</p><p> </p> <p> 2. 選擇「香港 - 東亞企業網上銀行」。</p><p> </p> <p> 3. 輸入用戶識別碼及密碼登入東亞企業網上銀行。</p><p> </p> <p> 4. 於彈窗提示中按「設置H2H API密碼」，或按右上角的「簡介」後點擊「H2H API密碼」。</p><p> </p> <p> 5. 輸入「新密碼」、「確認新密碼」及由獲授權人士或系統管理員提供的 6 位數字「H2H API密碼設定碼」以完成驗證。</p><p> </p> <p>請注意，H2H API密碼設定碼於審批後 24 小時失效。</p><p> </p> <p>如有垂詢，請致電本行：(852) 2211 1321。</p><p> </p> <p>感謝使用本行服務。</p><p> </p> <p>=======================================================================</p><p> </p> <p>謹啓</p><p> </p> <p>東亞銀行有限公司</p><p> </p> <p>中英文本文義如有歧異，概以英文本為準。此乃電腦系統發出之電郵，請勿回覆此電郵和電郵內的超連結。</p>'),USER,SYSDATE,USER,SYSDATE,1,'A',TO_CLOB('BEA Corporate Online : H2H API Password Setup Code Approved 東亞企業網上銀行：銀企直連密碼設定碼已獲批准'),'CZ','OBDX_BU');

INSERT INTO DIGX_EP_EVT_REC_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostApiPassword.activateOnUserApproval','HTH_API_PASSWORD_CODE_APPROVED_COMPANY_EMAIL_EVENT','A','HTH_API_PWD_CODE_COMPANY_EMAIL_zh-Hans-CN','EMAIL','0','N','EXTERNAL',NULL,'M','CZ','zh-Hans-CN',NULL,'NA',0,NULL,'USER');

-- User-access notification bindings
INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HostToHostUserAccess.submit','HTH user accounts and service access notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_PM_EVENT_ALL_B
 (EVENT_CODE,EVENT_DESC,PRODUCT_CLASS,PRICING_EVENT_TYPE,ALERT_EVENT_TYPE,FINANCIAL_TYPE,PRICING_DOMAIN_CATEGORY,ACCT_DOMAIN_CATEGORY,ALERTS_FLAG,FEES_FLAG,DOCUMENTATION_FLAG,ACCOUNTING_FLAG,ACCT_ENTRY_FLAG,DOMAIN_CODE,REWARDS_FLAG,RESTRICT_OFFER_FLAG,TASK_NAME,FEE_RECOGNITION_BRANCH_TYPE,DOMAIN_GEN_BANK_LEVEL_FLAG,DOMAIN_SPE_BANK_LEVEL_FLAG,TXN_RES_FLAG)
 VALUES ('HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification',NULL,NULL,NULL,NULL,NULL,NULL,'Y','N','N','N','N',NULL,'N','N',NULL,NULL,'N','N','N');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
 R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
 FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='EMAIL';

INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
 R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
 FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='SMS';

INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
 R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
 FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL';

INSERT INTO DIGX_MD_SERVICE_ATTR (COD_SERVICE_ATTR_ID,TYP_DATA_AVAIL,TYP_DATA_SRC,COD_ATTR_ID,COD_SERVICE_ID,PARAMETER_NAME,REF_ENT_DEFN_ID,KEY_SERVICE_ATTR_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,REF_FIELD_DEFN_ID)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,M.TYP_DATA_AVAIL,M.TYP_DATA_SRC,M.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit',
 M.PARAMETER_NAME,M.REF_ENT_DEFN_ID,M.KEY_SERVICE_ATTR_ID,USER,SYSDATE,USER,SYSDATE,1,M.OBJECT_STATUS,M.REF_FIELD_DEFN_ID
 FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
 JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
 JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;

INSERT INTO DIGX_EP_MSG_SRC_B (COD_MESS_TMPL_ID,COD_ATTR_ID,COD_ACT_ID,COD_SERVICE_ATTR_ID,DETERMINANT_VALUE)
 SELECT DISTINCT R.TEMPLATE_ID,S.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.submit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,'OBDX_BU'
 FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
 JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
 JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;

INSERT INTO DIGX_EP_ACT_B
 (COD_ACT_ID,TXT_ACT_NAME,TXT_ACT_DESC,MODULE_TYPE,FLG_IP_REQD,FLG_OP_REQD,FLG_LOG_REQD,TXT_LOG_CLASS,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HostToHostUserAccess.edit','HTH user accounts and service access notification','BO',NULL,NULL,NULL,NULL,USER,SYSDATE,USER,SYSDATE,1,'A','CZ');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','HTH user accounts and service access notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_ACT_EVT_B
 (COD_ACT_ID,COD_EVENT_ID,TXT_ACT_EVT_DESC,TXT_EVT_TYP,TXT_ACT_EVT_TYP,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','HTH user accounts and service access notification','OTHER','ONLINE','CZ');

INSERT INTO DIGX_EP_ACT_EVT_ACN_B
 (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,FLG_TRANSACTIONAL,ACTION_SOURCE,COD_DEC_ID,FLG_CONDITIONAL,COD_ACN_TMPL_ID,ALERT_NAME,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,NUM_RETRY_CNT,FLG_RETRY_ALLOWED,EXPIRY_DATE,ALERT_TYPE,ALERT_DISPATCH_TYPE,OBJECT_STATUS,DOMAIN_OBJECT_EXTN)
 VALUES ('com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A','N',NULL,'0','N','1','HTH user accounts and service access notification',USER,SYSDATE,USER,SYSDATE,1,0,'N',DATE '2099-12-31','M','I','A','CZ');

INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
 R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
 FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='EMAIL';

INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_UPDATE','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
 R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
 FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP='SMS';

INSERT INTO DIGX_EP_EVT_REC_B (COD_ACT_ID,COD_EVENT_ID,COD_ACTION_ID,COD_MSG_TMPL_ID,TXT_DEST_TYP,COD_DEC_ID,FLG_CONDITIONAL,SUBSCRIBER_TYPE,RECIPIENT_TYPE,ALERTTYPE,DOMAIN_OBJECT_EXTN,LOCALE,GROUPE_NAME,BANKER_TYPE,AMOUNT,UNSECURE_MSG_TMPL_ID,SUBSCRIBER_VALUE)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','HTH_USER_ACCOUNT_ACCESS_COMPANY','A',R.COD_MSG_TMPL_ID,R.TXT_DEST_TYP,'0','N','EXTERNAL',NULL,'M','CZ',
 R.LOCALE,NULL,'NA',0,R.UNSECURE_MSG_TMPL_ID,'USER'
 FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL';

INSERT INTO DIGX_MD_SERVICE_ATTR (COD_SERVICE_ATTR_ID,TYP_DATA_AVAIL,TYP_DATA_SRC,COD_ATTR_ID,COD_SERVICE_ID,PARAMETER_NAME,REF_ENT_DEFN_ID,KEY_SERVICE_ATTR_ID,CREATED_BY,CREATION_DATE,LAST_UPDATED_BY,LAST_UPDATED_DATE,OBJECT_VERSION_NUMBER,OBJECT_STATUS,REF_FIELD_DEFN_ID)
 SELECT DISTINCT 'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,M.TYP_DATA_AVAIL,M.TYP_DATA_SRC,M.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit',
 M.PARAMETER_NAME,M.REF_ENT_DEFN_ID,M.KEY_SERVICE_ATTR_ID,USER,SYSDATE,USER,SYSDATE,1,M.OBJECT_STATUS,M.REF_FIELD_DEFN_ID
 FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
 JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
 JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;

INSERT INTO DIGX_EP_MSG_SRC_B (COD_MESS_TMPL_ID,COD_ATTR_ID,COD_ACT_ID,COD_SERVICE_ATTR_ID,DETERMINANT_VALUE)
 SELECT DISTINCT R.TEMPLATE_ID,S.COD_ATTR_ID,'com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit','com.ofss.digx.cz.bea.app.hosttohost.service.HostToHostUserAccess.edit.1216.bco.' || TO_CHAR(R.TEMPLATE_NO) || '.' || S.COD_ATTR_ID,'OBDX_BU'
 FROM (SELECT TEMPLATE_ID, ROW_NUMBER() OVER (ORDER BY TEMPLATE_ID) TEMPLATE_NO FROM (SELECT R.COD_MSG_TMPL_ID TEMPLATE_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) UNION SELECT R.UNSECURE_MSG_TMPL_ID FROM DIGX_EP_EVT_REC_B R WHERE R.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND R.COD_EVENT_ID='USER_ACCOUNT_ACCESS_UPDATE' AND R.COD_ACTION_ID='A' AND ((R.SUBSCRIBER_TYPE='CORPORATE' AND R.SUBSCRIBER_VALUE='USER' AND R.TXT_DEST_TYP IN ('EMAIL','SMS')) OR (R.SUBSCRIBER_TYPE='PARTY' AND R.SUBSCRIBER_VALUE='CUSTOMER' AND R.TXT_DEST_TYP='EMAIL')) AND R.UNSECURE_MSG_TMPL_ID IS NOT NULL)) R
 JOIN DIGX_EP_MSG_SRC_B S ON S.COD_MESS_TMPL_ID=R.TEMPLATE_ID AND S.COD_ACT_ID='com.ofss.digx.app.access.service.account.party.user.UserAccountAccess.update' AND S.DETERMINANT_VALUE='OBDX_BU'
 JOIN DIGX_MD_SERVICE_ATTR M ON M.COD_SERVICE_ATTR_ID=S.COD_SERVICE_ATTR_ID;
