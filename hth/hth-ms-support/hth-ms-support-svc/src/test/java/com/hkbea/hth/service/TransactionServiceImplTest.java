package com.hkbea.hth.service;

import com.baomidou.mybatisplus.core.conditions.Wrapper;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.hkbea.common.exception.ParameterException;
import com.hkbea.common.exception.ServiceException;
import com.hkbea.hth.bg3.api.AccountApi;
import com.hkbea.hth.bg3.model.bg9ch7e0.response.*;
import com.hkbea.hth.bg3.model.bgnc400.response.Bgnc400iResponse;
import com.hkbea.hth.bg3.model.bgnc400.response.DfhcommareaRes400i;
import com.hkbea.hth.bg3.model.bgnc400.response.E5002Output400i;
import com.hkbea.hth.bg3.model.bgnc400.response.Qxec5002Res400i;
import com.hkbea.hth.bg3.model.bgnc401.response.Bgnc401Response;
import com.hkbea.hth.bg3.model.bgnc401.response.DfhcommareaRes401;
import com.hkbea.hth.bg3.model.bgnc401.response.E5002Output401;
import com.hkbea.hth.bg3.model.bgnc401.response.Qxec5002Res401;
import com.hkbea.hth.bg3.model.bgnc401.utils.Bgnc401OutputMsgParser;
import com.hkbea.hth.bg3.model.bgnc401.utils.Bgnc401o;
import com.hkbea.hth.config.OpcodeMapping;
import com.hkbea.hth.dto.AccountInfoDto;
import com.hkbea.hth.entity.ConfigAll;
import com.hkbea.hth.exception.HTHSupportErrorMapping;
import com.hkbea.hth.mapper.BatchTxnHistoryMapper;
import com.hkbea.hth.mapper.ConfigAllMapper;
import com.hkbea.hth.mapper.PartyAccountMapper;
import com.hkbea.hth.model.*;
import com.hkbea.hth.service.payment.TransactionServiceImpl;
import com.hkbea.hth.utils.FineGrainedEntitlementUtil;
import com.hkbea.hth.utils.PartyResolver;
import jakarta.servlet.http.HttpServletRequest;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.junit.jupiter.api.extension.ExtendWith;
import org.mockito.ArgumentMatchers;
import org.mockito.InjectMocks;
import org.mockito.Mock;
import org.mockito.junit.jupiter.MockitoExtension;

import java.lang.reflect.Field;
import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.util.Arrays;
import java.util.Collections;
import java.util.HashMap;
import java.util.List;
import java.util.Map;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.ArgumentMatchers.*;
import static org.mockito.Mockito.lenient;
import static org.mockito.Mockito.mockStatic;
import static org.mockito.Mockito.times;
import static org.mockito.Mockito.verify;
import static org.mockito.Mockito.when;

@ExtendWith(MockitoExtension.class)
class TransactionServiceImplTest {

    @Mock private AccountApi accountApi;
    @Mock private BatchTxnHistoryMapper batchTxnHistoryMapper;
    @Mock private OpcodeMapping opcodeMapping;
    @Mock private PartyResolver partyResolver;
    @Mock private PartyAccountMapper partyAccountMapper;
    @Mock private ConfigAllMapper configAllMapper;
    @Mock private FineGrainedEntitlementUtil fineGrainedEntitlementUtil;
    @Mock private HttpServletRequest httpServletRequest;

    @InjectMocks
    private TransactionServiceImpl service;

    private static final String PARTY_ID = "01552168032777";
    private static final String ACCT_ID_18 = "001505216815032777";
    private static final String ACCT_NO = "01552168032777";
    private static final String ACCT_TYPE = "SSA";
//    private static final String TODAY = LocalDate.now().format(DateTimeFormatter.ISO_LOCAL_DATE);
    private static final String TODAY = "2042-01-15";
//    private static final String YESTERDAY = LocalDate.now().minusDays(1).format(DateTimeFormatter.ISO_LOCAL_DATE);
    private static final String YESTERDAY = "2042-01-01";
    private static final String HOST_DATE = "HTH_Host_Date";

    @BeforeEach
    void setUp() throws Exception {
        Field declaredField = TransactionServiceImpl.class.getDeclaredField("dateFlag");
        declaredField.setAccessible(true);
        declaredField.set(service,true);
        // inquireTransactions runs the fine-grained entitlement check first and
        // derives the path from the request URI.
        lenient().when(httpServletRequest.getRequestURI())
                .thenReturn("/hth/api/account/v1/transaction-inquiry");
    }

    private AccountInfoDto buildAcctDto() {
        AccountInfoDto dto = new AccountInfoDto();
        dto.setAccountId(ACCT_ID_18);
        dto.setAccountNumber(ACCT_NO);
        dto.setAccountName("TEST CORP");
        dto.setAccountType(ACCT_TYPE);
        return dto;
    }

    private Bgech7e0Response buildAcctInfoResp() {
        Bgech7e0Response resp = new Bgech7e0Response();
        DfhcommareaRes7e0 dfh = new DfhcommareaRes7e0();
        QaechccRes7e0 q = new QaechccRes7e0();
        Bgech7e0Res b = new Bgech7e0Res();
        Eh7e0Output out = new Eh7e0Output();
        out.setEh7e0CodReturnO("00");
        out.setEh7e0CodProductO("6805");
        out.setEh7e0FccO("HKD");
        out.setEh7e0AccLongEnameO("TEST CORP LTD");
        out.setEh7e0FlgStatusO("A");
        out.setEh7e0FlgDormantO("N");
        b.setEh7e0Output(out);
        q.setBgech7e0(b);
        dfh.setQaechcc(q);
        resp.setDfhcommarea(dfh);
        return resp;
    }

    private Bgnc401Response buildEmpty401Resp() {
        Bgnc401Response resp = new Bgnc401Response();
        DfhcommareaRes401 dfh = new DfhcommareaRes401();
        Qxec5002Res401 q = new Qxec5002Res401();
        E5002Output401 out = new E5002Output401();
        out.setE5002ReturnCode("00");
        out.setE5002OutputMsg(null);
        q.setE5002Output(out);
        dfh.setQxec5002(q);
        resp.setDfhcommarea(dfh);
        return resp;
    }

    private Bgnc400iResponse buildEmpty400iResp() {
        Bgnc400iResponse resp = new Bgnc400iResponse();
        DfhcommareaRes400i dfh = new DfhcommareaRes400i();
        Qxec5002Res400i q = new Qxec5002Res400i();
        E5002Output400i out = new E5002Output400i();
        out.setE5002ReturnCode("00");
        out.setE5002OutputMsg(null);
        q.setE5002Output(out);
        dfh.setQxec5002(q);
        resp.setDfhcommarea(dfh);
        return resp;
    }

    private TransactionItem buildTxnItem(String num, String date, String ccy, String txnType) {
        TransactionItem item = new TransactionItem();
        item.setDateStr(date);
        item.setTime("10:00:00");
        item.setCurrency(ccy);
        item.setNumberOfTrans(num);
        item.setDescription("TEST TXN");
        item.setTxnRef1("REF1");
        item.setTxnRef2("REF2");
        item.setTxnRef3("REF3");
        item.setTransactionType(txnType);
        item.setOpcode("OP01");
        if ("D".equals(txnType)) item.setDebitAmount(new BigDecimal("500.00"));
        else item.setCreditAmount(new BigDecimal("500.00"));
        return item;
    }

    private void mockCommon() {
        lenient().when(partyResolver.resolvePartyId()).thenReturn(PARTY_ID);
        lenient().when(partyAccountMapper.selectAccountInfo(eq(PARTY_ID), eq(ACCT_NO), ArgumentMatchers.nullable(String.class)))
                .thenReturn(Collections.singletonList(buildAcctDto()));
        lenient().when(accountApi.queryAccountInfo(any())).thenReturn(buildAcctInfoResp());

        ConfigAll hostDateConfig = new ConfigAll();
        hostDateConfig.setPropId(HOST_DATE);
        hostDateConfig.setPropValue("20420116");

        lenient().when(configAllMapper.selectOne(
                ArgumentMatchers.<Wrapper<ConfigAll>>any()
        )).thenReturn(hostDateConfig);
    }

    // ==================== enquiry validation ====================

    @Test
    void testEnquire_NullRequest() {
        ParameterException ex = assertThrows(ParameterException.class,
                () -> service.enquireTransactions(null));
        assertEquals(HTHSupportErrorMapping.MANDATORY_PARAM_MISSING_EXCEPTION, ex.getErrCode());
    }

    @Test
    void testEnquire_EmptyAccountNumber() {
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber("");
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("TODAY");
        ParameterException ex = assertThrows(ParameterException.class,
                () -> service.enquireTransactions(req));
        assertEquals(HTHSupportErrorMapping.MANDATORY_PARAM_MISSING_EXCEPTION, ex.getErrCode());
    }

    @Test
    void testEnquire_InvalidAccountFormat() {
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber("123");
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("TODAY");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_NullTransactionPeriod() {
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_InvalidTransactionPeriod() {
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("INVALID");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_InvalidAccountType() {
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType("ABC");
        req.setTransactionPeriod("TODAY");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    // ==================== enquiry TODAY branch ====================

    @Test
    void testEnquire_Today_EmptyResult() {
        mockCommon();
        lenient().when(accountApi.queryTransactionHistory(any())).thenReturn(buildEmpty401Resp());

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("TODAY");
        req.setCurrency("HKD");

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals("000", resp.getResponseCode());
        assertEquals("CURSOR", resp.getPagination().getMode());
        assertTrue(resp.getPagination().getTransactions().isEmpty());
        assertFalse(resp.getPagination().getHasMoreData());
    }

    @Test
    void testEnquire_Today_Bg3NullResponse() {
        mockCommon();
        when(accountApi.queryTransactionHistory(any())).thenReturn(null);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("TODAY");
        req.setCurrency("HKD");

        ServiceException ex = assertThrows(ServiceException.class,
                () -> service.enquireTransactions(req));
        assertEquals(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION, ex.getErrCode());
    }

    @Test
    void testEnquire_AccountNotFound() {
        when(partyResolver.resolvePartyId()).thenReturn(PARTY_ID);
        when(partyAccountMapper.selectAccountInfo(eq(PARTY_ID), eq(ACCT_NO), ArgumentMatchers.nullable(String.class)))
                .thenReturn(Collections.singletonList(buildAcctDto()));
        when(accountApi.queryAccountInfo(any())).thenReturn(null);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("TODAY");

        ServiceException ex = assertThrows(ServiceException.class,
                () -> service.enquireTransactions(req));
        assertEquals(HTHSupportErrorMapping.ACCOUNT_NOT_FOUND_EXCEPTION, ex.getErrCode());
    }

    @Test
    void testEnquire_Today_InvalidCursorFormat() {
        mockCommon();

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("TODAY");
        req.setCurrency("HKD");
        req.setQueryNextPage(true);
        req.setCursor("abc");

        ParameterException ex = assertThrows(ParameterException.class,
                () -> service.enquireTransactions(req));
        assertEquals(HTHSupportErrorMapping.INVALID_CURSOR_FORMAT_EXCEPTION, ex.getErrCode());
    }

    // ==================== enquiry DATE_RANGE branch ====================

    @Test
    void testEnquire_DateRange_Success() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.singletonList(item));
        page.setTotal(1);
        page.setPages(1);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), any())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(TODAY);
        req.setPageNum(1);
        req.setPageSize(50);

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals("PAGE", resp.getPagination().getMode());
        assertEquals(1, resp.getPagination().getTransactions().size());
    }

    @Test
    void testEnquire_DateRange_MissingDates() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setPageNum(1);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_InvalidDateFormat() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate("bad-date");
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_FromAfterTo() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(LocalDate.now().minusDays(2).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setPageNum(1);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_ToDateNotBeforeToday() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(LocalDate.now().minusDays(10).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setToDate(TODAY);
        req.setPageNum(1);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_Exceeds60Days() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(LocalDate.now().minusDays(70).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_ExceedsTwoYears() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(LocalDate.now().minusYears(3).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setToDate(LocalDate.now().minusYears(3).plusDays(10).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setPageNum(1);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_InvalidPageNum() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(0);
        req.setPageSize(50);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_InvalidPageSize() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(100);
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_DefaultPageNumAndSize() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.singletonList(item));
        page.setTotal(1);
        page.setPages(1);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), any())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(TODAY);

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertEquals(1, resp.getPagination().getPageNum());
        assertEquals(50, resp.getPagination().getPageSize());
    }

    @Test
    void testEnquire_DateRange_CategoryDebit_MissingMinAmount() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("DEBIT_AMT");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryDebit_InvalidAmountRange() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("DEBIT_AMT");
        req.setMinAmount(new BigDecimal("1000.00"));
        req.setMaxAmount(new BigDecimal("500.00"));
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryDebit_NonPositiveAmount() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("DEBIT_AMT");
        req.setMinAmount(new BigDecimal("0"));
        req.setMaxAmount(new BigDecimal("500.00"));
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryDebit_MissingMaxAmount() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("DEBIT_AMT");
        req.setMinAmount(new BigDecimal("100.00"));
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryChequeNo_MissingChequeNumber() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("CHEQUE_NO");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryChequeNo_InvalidFormat() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("CHEQUE_NO");
        req.setChequeNumber("12345678");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryDesc_MissingDescription() {
        mockCommon();
        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("DESC");
        assertThrows(ParameterException.class, () -> service.enquireTransactions(req));
    }

    @Test
    void testEnquire_DateRange_CategoryCredit_Success() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "C");
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.singletonList(item));
        page.setTotal(1);
        page.setPages(1);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), any())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("CREDIT_AMT");
        req.setMinAmount(new BigDecimal("100.00"));
        req.setMaxAmount(new BigDecimal("500.00"));

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals(1, resp.getPagination().getTransactions().size());
    }

    @Test
    void testEnquire_DateRange_ChequeNo_Success() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.singletonList(item));
        page.setTotal(1);
        page.setPages(1);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), anyString())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("CHEQUE_NO");
        req.setChequeNumber("123456");

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals(1, resp.getPagination().getTransactions().size());
    }

    @Test
    void testEnquire_DateRange_Desc_Success() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.singletonList(item));
        page.setTotal(1);
        page.setPages(1);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), any())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCategory("DESC");
        req.setDescription("SALARY");

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals(1, resp.getPagination().getTransactions().size());
    }

    @Test
    void testEnquire_DateRange_EmptyResult() {
        mockCommon();
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.emptyList());
        page.setTotal(0);
        page.setPages(0);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), any())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals(0, resp.getPagination().getTransactions().size());
        assertFalse(resp.getPagination().getHasMoreData());
    }

    @Test
    void testEnquire_DateRange_MultiCurrency() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "MST", "D");
        Page<TransactionItem> page = new Page<>(1, 50);
        page.setRecords(Collections.singletonList(item));
        page.setTotal(1);
        page.setPages(1);

        when(batchTxnHistoryMapper.selectBatchTxnHistoryByPage(any(), anyString(), anyString(), anyString(), anyString(),
                any(), any(), any(), any(), any())).thenReturn(page);

        TransactionEnquiryRequest req = new TransactionEnquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setTransactionPeriod("DATE_RANGE");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageNum(1);
        req.setPageSize(50);
        req.setCurrency("MST");

        TransactionEnquiryResponse resp = service.enquireTransactions(req);
        assertNotNull(resp);
        assertEquals(1, resp.getPagination().getTransactions().size());
    }

    // ==================== inquiry validation ====================

    @Test
    void testInquire_NullRequest() {
        ParameterException ex = assertThrows(ParameterException.class,
                () -> service.inquireTransactions(null));
        assertEquals(HTHSupportErrorMapping.MANDATORY_PARAM_MISSING_EXCEPTION, ex.getErrCode());
    }

    @Test
    void testInquire_EmptyAccountNumber() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber("");
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_InvalidAccountFormat() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber("123");
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_InvalidAccountType() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType("ABC");
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_MissingDates() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_FromAfterTo() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(TODAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(10);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_ToDateAfterToday() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(TODAY);
        req.setToDate(LocalDate.now().plusDays(1).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setPageSize(10);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_Exceeds60Days() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(LocalDate.now().minusDays(70).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setToDate(TODAY);
        req.setPageSize(10);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_ExceedsTwoYears() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(LocalDate.now().minusYears(3).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setToDate(LocalDate.now().minusYears(3).plusDays(10).format(DateTimeFormatter.ISO_LOCAL_DATE));
        req.setPageSize(10);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_InvalidPageSize_TooSmall() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(0);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_InvalidPageSize_TooLarge() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(100);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_InvalidCursorFormat() {
        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setCursor("abc");
        req.setPageSize(10);
        assertThrows(ParameterException.class, () -> service.inquireTransactions(req));
    }

    @Test
    void testInquire_AccountNotFound() {
        when(partyResolver.resolvePartyId()).thenReturn(PARTY_ID);
        when(partyAccountMapper.selectAccountInfo(eq(PARTY_ID), eq(ACCT_NO), ArgumentMatchers.nullable(String.class)))
                .thenReturn(Collections.emptyList());
        ConfigAll hostDateConfig = new ConfigAll();
        hostDateConfig.setPropId(HOST_DATE);
        hostDateConfig.setPropValue("20420116");

        when(configAllMapper.selectOne(
                ArgumentMatchers.<Wrapper<ConfigAll>>any()
        )).thenReturn(hostDateConfig);

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(10);

        ServiceException ex = assertThrows(ServiceException.class,
                () -> service.inquireTransactions(req));
        assertEquals(HTHSupportErrorMapping.ACCOUNT_NOT_FOUND_EXCEPTION, ex.getErrCode());
    }

    // ==================== inquiry toDate < today (DB only) ====================

    @Test
    void testInquire_ToDateBeforeToday_Success() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenAnswer(invocation ->
                invocation.getArgument(4) == null
                        ? Collections.singletonList(item)
                        : Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals("000", resp.getResponseCode());
        assertEquals(1, resp.getPagination().getTransactions().size());
        assertFalse(resp.getPagination().getHasMoreData());
    }

    @Test
    void testInquire_ToDateBeforeToday_EmptyResult() {
        mockCommon();
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals(0, resp.getPagination().getTransactions().size());
        assertFalse(resp.getPagination().getHasMoreData());
    }

    @Test
    void testInquire_ToDateBeforeToday_WithCursor_Success() {
        mockCommon();
        TransactionItem item = buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.singletonList(item), Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setCursor("000000001");
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals(1, resp.getPagination().getTransactions().size());
    }

    @Test
    void testInquire_ToDateBeforeToday_WithCursor_NotFoundInHistory() {
        mockCommon();
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setCursor("000000001");
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertTrue(resp.getPagination().getTransactions().isEmpty());
        assertFalse(resp.getPagination().getHasMoreData());
    }

    @Test
    void testInquire_ToDateBeforeToday_ReturnsRowsInRange() {
        mockCommon();
        TransactionItem item1 = buildTxnItem("000000002", YESTERDAY, "HKD", "D");
        TransactionItem item2 = buildTxnItem("000000001", YESTERDAY, "HKD", "C");
        // first call returns 2 items
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenAnswer(invocation ->
                invocation.getArgument(4) == null
                        ? Arrays.asList(item1, item2)
                        : Collections.singletonList(item1));

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals(2, resp.getPagination().getTransactions().size());
        assertFalse(resp.getPagination().getHasMoreData());
        assertNull(resp.getPagination().getNextCursor());
    }

    private TransactionInquiryRequest historyRequest(String toDate) {
        TransactionInquiryRequest request = new TransactionInquiryRequest();
        request.setAccountNumber(ACCT_NO);
        request.setFromDate(YESTERDAY);
        request.setToDate(toDate);
        request.setPageSize(2);
        return request;
    }

    private void mockHistory(String toDate, List<String> references) {
        List<TransactionItem> rows = references.stream()
                .map(ref -> buildTxnItem(ref, YESTERDAY, "HKD", "D")).toList();
        // A later first transaction reproduces the mixed-date UAT control.
        rows.getFirst().setDateStr(toDate);
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(
                eq(ACCT_ID_18), eq("HKD"), eq(YESTERDAY), eq(toDate), any(), anyInt()))
                .thenAnswer(call -> {
                    Long cursor = call.getArgument(4);
                    int limit = call.getArgument(5);
                    return rows.stream()
                            .filter(row -> cursor == null || Long.parseLong(row.getNumberOfTrans()) < cursor)
                            .limit(limit).toList();
                });
    }

    private void assertInquiryPage(TransactionInquiryRequest request, String nextCursor, String... expectedRefs) {
        TransactionInquiryResponse.Pagination page = service.inquireTransactions(request).getPagination();
        assertEquals(List.of(expectedRefs), page.getTransactions().stream()
                .map(TransactionItem::getNumberOfTrans).toList());
        assertEquals(expectedRefs.length, page.getPageSize());
        assertEquals(nextCursor != null, page.getHasMoreData());
        assertEquals(nextCursor, page.getNextCursor());
        request.setCursor(page.getNextCursor());
    }

    @Test
    void followsHistoricalCursorUntilAllFiveTransactionsHaveBeenReturned() {
        mockCommon();
        mockHistory("2042-01-06", List.of("000000005", "000000004", "000000003", "000000002", "000000001"));
        TransactionInquiryRequest request = historyRequest("2042-01-06");

        assertInquiryPage(request, "000000004", "000000005", "000000004");
        assertInquiryPage(request, "000000002", "000000003", "000000002");
        assertInquiryPage(request, null, "000000001");
    }

    @Test
    void numericDbReferenceCanBeReusedAsANineDigitCursor() {
        mockCommon();
        mockHistory(YESTERDAY, List.of("5", "4", "3"));
        TransactionInquiryRequest request = historyRequest(YESTERDAY);

        assertInquiryPage(request, "000000004", "5", "4");
        assertInquiryPage(request, null, "3");
    }

    @Test
    void fullFinalHistoricalPageHasNoContinuation() {
        mockCommon();
        mockHistory(YESTERDAY, List.of("000000004", "000000003", "000000002", "000000001"));
        TransactionInquiryRequest request = historyRequest(YESTERDAY);

        assertInquiryPage(request, "000000003", "000000004", "000000003");
        assertInquiryPage(request, null, "000000002", "000000001");
    }

    @Test
    void followsDatabaseCursorAcrossThreePagesWhenInquiryEndsYesterday() {
        mockCommon();
        when(accountApi.queryTransactionHistory(any())).thenReturn(buildEmpty401Resp());
        mockHistory("2042-01-14", List.of("000000005", "000000004", "000000003", "000000002", "000000001"));
        mockCursorCache();
        TransactionInquiryRequest request = historyRequest(TODAY); // host date is 16 January

        assertInquiryPage(request, "000000004", "000000005", "000000004");
        assertInquiryPage(request, "000000002", "000000003", "000000002");
        assertInquiryPage(request, null, "000000001");
    }

    private void mockCursorCache() {
        // Replay the cursor-source entries written on previous requests.
        Map<String, String> sources = new HashMap<>();
        when(opcodeMapping.putCursorSource(eq(PARTY_ID), eq(ACCT_NO), eq(ACCT_ID_18), eq("HKD"),
                anyString(), anyString())).thenAnswer(call -> {
                    String source = call.getArgument(5);
                    sources.put(call.getArgument(4), source);
                    return source;
                });
        when(opcodeMapping.getCursorSource(eq(PARTY_ID), eq(ACCT_NO), eq(ACCT_ID_18), eq("HKD"),
                anyString())).thenAnswer(call -> sources.get(call.getArgument(4)));
    }

    private Bgnc401o bg3Row(String reference) {
        Bgnc401o row = new Bgnc401o();
        row.setN401oNumOpe(reference);
        row.setN401oDatOperation(TODAY);
        row.setN401oTimOperation("10:00:00");
        row.setN401oAcCcy("HKD");
        return row;
    }

    @Test
    void fullBg3PageContinuesAtFirstDbRowEvenIfDbReferencesAreHigher() {
        mockCommon();
        mockCursorCache();
        mockHistory("2042-01-14", List.of("000000100", "000000099", "000000098"));
        Bgnc401Response bg3 = buildEmpty401Resp();
        bg3.getDfhcommarea().getQxec5002().getE5002Output().setE5002OutputMsg("BG3_PAGE");
        when(accountApi.queryTransactionHistory(any())).thenReturn(bg3, buildEmpty401Resp());
        when(accountApi.queryTransactionDetail(any())).thenReturn(buildEmpty400iResp());
        TransactionInquiryRequest request = historyRequest(TODAY);

        try (var parser = mockStatic(Bgnc401OutputMsgParser.class)) {
            parser.when(() -> Bgnc401OutputMsgParser.convertBgnc401oListFromHexString("BG3_PAGE"))
                    .thenReturn(List.of(bg3Row("000000002"), bg3Row("000000001")));
            assertInquiryPage(request, "000000001", "000000002", "000000001");
            assertInquiryPage(request, "000000099", "000000100", "000000099");
            assertInquiryPage(request, null, "000000098");
        }
        verify(accountApi, times(2)).queryTransactionDetail(any());
    }

    @Test
    void bg3LookaheadIsReturnedOnNextPageAndExactFinalPageStops() {
        mockCommon();
        mockCursorCache();
        Bgnc401Response bg3 = buildEmpty401Resp();
        bg3.getDfhcommarea().getQxec5002().getE5002Output().setE5002OutputMsg("BG3_PAGE");
        when(accountApi.queryTransactionHistory(any())).thenReturn(bg3);
        when(accountApi.queryTransactionDetail(any())).thenReturn(buildEmpty400iResp());
        TransactionInquiryRequest request = historyRequest(TODAY);
        request.setFromDate(TODAY);

        try (var parser = mockStatic(Bgnc401OutputMsgParser.class)) {
            parser.when(() -> Bgnc401OutputMsgParser.convertBgnc401oListFromHexString("BG3_PAGE"))
                    .thenReturn(List.of(bg3Row("000000004"), bg3Row("000000003"),
                            bg3Row("000000002"), bg3Row("000000001")));
            assertInquiryPage(request, "000000003", "000000004", "000000003");
            verify(accountApi, times(2)).queryTransactionDetail(any());
            assertInquiryPage(request, null, "000000002", "000000001");
        }
        verify(accountApi, times(4)).queryTransactionDetail(any());
    }

    @Test
    void mergedPageHasMoreWhenTwoIndividuallyCompleteAccountPagesOverflow() {
        mockCommon();
        AccountInfoDto secondAccount = buildAcctDto();
        secondAccount.setAccountId("000000000000000002");
        when(partyAccountMapper.selectAccountInfo(PARTY_ID, ACCT_NO, null))
                .thenReturn(List.of(buildAcctDto(), secondAccount));
        mockHistory(YESTERDAY, List.of("000000005", "000000004"));
        TransactionItem older = buildTxnItem("000000003", YESTERDAY, "HKD", "D");
        older.setTime("09:00:00");
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(eq(secondAccount.getAccountId()), eq("HKD"),
                eq(YESTERDAY), eq(YESTERDAY), any(), anyInt()))
                .thenReturn(List.of(older));
        TransactionInquiryRequest request = historyRequest(YESTERDAY);

        assertInquiryPage(request, "000000004", "000000005", "000000004");
        assertInquiryPage(request, null, "000000003");
    }

    @Test
    void testInquire_ToDateBeforeToday_MultiCurrency() {
        mockCommon();
        AccountInfoDto multiCurrencyAccount = buildAcctDto();
        multiCurrencyAccount.setProductCurrency("MST,HKD");
        lenient().when(partyAccountMapper.selectAccountInfo(eq(PARTY_ID), eq(ACCT_NO), ArgumentMatchers.nullable(String.class)))
                .thenReturn(Collections.singletonList(multiCurrencyAccount));
        Bgech7e0Response multiCurrencyResponse = buildAcctInfoResp();
        multiCurrencyResponse.getDfhcommarea().getQaechcc().getBgech7e0().getEh7e0Output().setEh7e0FccO("MCY");
        lenient().when(accountApi.queryAccountInfo(any())).thenReturn(multiCurrencyResponse);
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        req.setPageSize(10);
        req.setCurrency("MST");

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals(0, resp.getPagination().getTransactions().size());
    }

    @Test
    void testInquire_DefaultPageSize() {
        mockCommon();
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(YESTERDAY);
        // pageSize not set

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
    }

    // ==================== inquiry toDate == today (TODAY + DB merge) ====================

    @Test
    void testInquire_ToDateToday_InitialQuery_TodayEmpty() {
        mockCommon();
        lenient().when(accountApi.queryTransactionHistory(any())).thenReturn(buildEmpty401Resp());
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.emptyList());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(TODAY);
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals(0, resp.getPagination().getTransactions().size());
        assertFalse(resp.getPagination().getHasMoreData());
    }

    @Test
    void testInquire_ToDateToday_InitialQuery_FromDateEqualsToDate() {
        mockCommon();
        lenient().when(accountApi.queryTransactionHistory(any())).thenReturn(buildEmpty401Resp());

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(TODAY);
        req.setToDate(TODAY);
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals("000", resp.getResponseCode());
        assertEquals(0, resp.getPagination().getTransactions().size());
    }

    @Test
    void testInquire_ToDateToday_CursorSourceBg3() {
        mockCommon();
        TransactionItem item =
                buildTxnItem("000000001", YESTERDAY, "HKD", "D");
        lenient().when(accountApi.queryTransactionHistory(any())).thenReturn(buildEmpty401Resp());
        when(opcodeMapping.getCursorSource(PARTY_ID, ACCT_NO, ACCT_ID_18, "HKD", "000010647"))
                .thenReturn("BG3");
        when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                any(), anyInt())).thenReturn(Collections.emptyList());
//        when(batchTxnHistoryMapper.selectTxnHistoryByCursor(
//                eq(ACCT_ID_18),
//                eq("2042-01-01"),
//                eq("2042-01-15"),
//                eq(10647L)
//        )).thenReturn(Collections.singletonList(item));

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(TODAY);
        req.setCursor("000010647");
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals("000", resp.getResponseCode());
    }

    @Test
    void testInquire_ToDateToday_CursorSourceDb() {
        mockCommon();
        TransactionItem item = buildTxnItem("000010550", YESTERDAY, "HKD", "D");
        lenient().when(opcodeMapping.getCursorSource(PARTY_ID, ACCT_NO, ACCT_ID_18, "HKD", "000010550"))
                .thenReturn("DB");
        lenient().when(batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(anyString(), anyString(), anyString(), anyString(),
                anyLong(), anyInt())).thenReturn(Collections.singletonList(item));

        TransactionInquiryRequest req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCT_NO);
        req.setAccountType(ACCT_TYPE);
        req.setFromDate(YESTERDAY);
        req.setToDate(TODAY);
        req.setCursor("000010550");
        req.setPageSize(10);

        TransactionInquiryResponse resp = service.inquireTransactions(req);
        assertNotNull(resp);
        assertEquals("000", resp.getResponseCode());
    }
}