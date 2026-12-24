package com.hkbea.hth.service.payment;

import com.baomidou.mybatisplus.core.conditions.query.LambdaQueryWrapper;
import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.core.toolkit.Wrappers;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.hkbea.common.cache.CacheConfig;
import com.hkbea.common.exception.ParameterException;
import com.hkbea.common.exception.ServiceException;
import com.hkbea.hth.bg3.api.AccountApi;
import com.hkbea.hth.bg3.model.bg9ch7e0.request.*;
import com.hkbea.hth.bg3.model.bg9ch7e0.response.Bgech7e0Response;
import com.hkbea.hth.bg3.model.bg9ch7e0.response.Eh7e0Output;
import com.hkbea.hth.bg3.model.bgnc400.request.*;
import com.hkbea.hth.bg3.model.bgnc400.response.Bgnc400iResponse;
import com.hkbea.hth.bg3.model.bgnc400.utils.Bgnc400OutputMsgParser;
import com.hkbea.hth.bg3.model.bgnc400.utils.bgnc4002;
import com.hkbea.hth.bg3.model.bgnc401.request.*;
import com.hkbea.hth.bg3.model.bgnc401.response.Bgnc401Response;
import com.hkbea.hth.bg3.model.bgnc401.utils.Bgnc401OutputMsgParser;
import com.hkbea.hth.bg3.model.bgnc401.utils.Bgnc401o;
import com.hkbea.hth.config.OpcodeMapping;
import com.hkbea.hth.dto.AccountInfoDto;
import com.hkbea.hth.entity.ConfigAll;
import com.hkbea.hth.exception.HTHSupportErrorMapping;
import com.hkbea.hth.mapper.*;
import com.hkbea.hth.model.*;
import com.hkbea.hth.utils.FineGrainedEntitlementUtil;
import com.hkbea.hth.utils.PartyResolver;
import jakarta.servlet.http.HttpServletRequest;
import jakarta.ws.rs.core.Context;
import jakarta.ws.rs.core.UriInfo;
import org.slf4j.Logger;
import org.slf4j.LoggerFactory;
import org.springframework.beans.factory.annotation.Autowired;
import org.springframework.beans.factory.annotation.Value;
import org.springframework.cache.Cache;
import org.springframework.cache.CacheManager;
import org.springframework.stereotype.Service;
import org.springframework.util.CollectionUtils;
import org.springframework.util.StringUtils;

import java.math.BigDecimal;
import java.time.LocalDate;
import java.time.format.DateTimeFormatter;
import java.time.format.DateTimeParseException;
import java.time.format.ResolverStyle;
import java.util.*;
import java.util.stream.Collectors;

@Service
public class TransactionServiceImpl {

    private static final Logger log = LoggerFactory.getLogger(TransactionServiceImpl.class);
    // Account number format regex: 14 or 15 digits only.
    private static final String ACCT_FMT_REGEX = "^\\d{14,15}$";
    private static final String ACCT_TYPE_REGEX = "^(CUR|SAV|TD|COL|SSA|AIO)$";
    private static final String CHEQUE_NO_REGEX = "^\\d{6}$";
    // Default Page Size
    private static final int DEFAULT_PAGE_SIZE = 50;
    private static final int MIN_HISTORY_CURSOR = 900_000_000;
    private static final int HISTORY_CURSOR_BLOCK_SIZE = 1_000;
    private static final String HOST_DATE = "HTH_Host_Date";

    // Cursor 格式正则：1~10 位纯数字
    private static final String CURSOR_REGEX = "^\\d{9}$";

    // Cursor 来源常量
    private static final String CURSOR_SOURCE_BG3 = "BG3";
    private static final String CURSOR_SOURCE_DB = "DB";

    @Value("${tran.dateFlag}")
    private Boolean dateFlag;

    @Autowired
    private AccountApi accountApi;

    @Autowired
    private BatchTxnHistoryMapper batchTxnHistoryMapper;

    @Autowired
    private OpcodeMapping opcodeMapping;

    @Autowired
    private CacheManager cacheManager;

    @Autowired
    private PartyResolver partyResolver;

    @Autowired
    private PartyAccountMapper partyAccountMapper;

    @Autowired
    private ConfigAllMapper configAllMapper;


    public TransactionEnquiryResponse enquireTransactions(TransactionEnquiryRequest request) {

        validateRequest(request);

        log.info("enquireTransactions: request = {}", request.toString());

        // Convert the 14- or 15-digit customer account number to an 18-digit internal account number for the BG3 API.
        String partyId = partyResolver.resolvePartyId();
        String accountId18 = partyAccountMapper.selectAccountInfo(partyId, request.getAccountNumber(), request.getAccountType())
                .getFirst()
                .getAccountId();

        // Use the currency value provided by the caller. If it is not provided, retrieve it by calling BG9CH7E0.
        String queryCurrency = request.getCurrency();
        Eh7e0Output acctInfo = queryAccountInfo(accountId18);
            if (acctInfo == null) throw new ServiceException(HTHSupportErrorMapping.ACCOUNT_NOT_FOUND_EXCEPTION);
        if (queryCurrency == null || queryCurrency.trim().isEmpty()) {
            queryCurrency = acctInfo.getEh7e0FccO();
        }

        String period = request.getTransactionPeriod();
        if ("TODAY".equals(period)) {
            return handleTodayBranch(request, accountId18, queryCurrency, acctInfo);
        } else if ("DATE_RANGE".equals(period)) {
            return handleDateRangeBranch(request, accountId18, queryCurrency, acctInfo);
        } else {
            throw new ParameterException(HTHSupportErrorMapping.INVALID_TRANSACTION_PERIOD_EXCEPTION);
        }
    }

    /**
     * TODAY Branch
     * Cursor-based pagination: Call the BGNC401 API to retrieve all transaction types for the current day.
     */
    private TransactionEnquiryResponse handleTodayBranch(TransactionEnquiryRequest req, String accountId18, String currency, Eh7e0Output acctInfo) {
        String today = getToDate();
        log.info("PROP_ID :{},PROP_VALUE :{}", HOST_DATE, today);
        boolean isNextPage = Boolean.TRUE.equals(req.getQueryNextPage());
        int pageSize = DEFAULT_PAGE_SIZE;
        List<TransactionItem> accumulated = new ArrayList<>();
        String nextCursor = null;
        boolean hasMoreData = false;
        int bgnc401CallCount = 0;

        // Parse the cursor to identify the initial finope value.
        int finope = 0;
        String continuation = "P";
        if (isNextPage && req.getCursor() != null && !req.getCursor().isEmpty()) {
            if (!req.getCursor().matches(CURSOR_REGEX)) {
                throw new ParameterException(HTHSupportErrorMapping.INVALID_CURSOR_FORMAT_EXCEPTION);
            }
            finope = Integer.parseInt(req.getCursor());
            continuation = "S";
        }

        /**
         * Iteratively call the BGNC401 API to retrieve transactions for all business types,
         * accumulating the results until pageSize records have been collected.
         */
        while (accumulated.size() < pageSize) {
            bgnc401CallCount++;
            Bgnc401Request bgReq = buildBgnc401Request(accountId18, currency, today, today, 0, continuation, finope, "");
            Bgnc401Response resp = accountApi.queryTransactionHistory(bgReq);

            if (resp == null) throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);

            var out = resp.getDfhcommarea().getQxec5002().getE5002Output();

            if (out == null) throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);

            if (!"00".equals(out.getE5002ReturnCode())) {
                log.warn("BGNC401 non-00 return code: code={}, msg={}", out.getE5002ReturnCode(), out.getE5002AppErrMsg());
            }
            List<TransactionItem> rawTxns = parseOutputMsg(out.getE5002OutputMsg());
            if (rawTxns.isEmpty()) {
                break;  // No Data
            }

            /**
             * For subsequent queries, remove duplicate boundary records by filtering out records
             * whose numberOfTrans is greater than or equal to finope.
             */
            if (finope > 0) {
                int finalFinope = finope;
                rawTxns = rawTxns.stream().filter(t -> t.getNumberOfTrans() == null || Integer.parseInt(t.getNumberOfTrans()) < finalFinope)
                        .collect(Collectors.toList());
            }
            if (rawTxns.isEmpty()) {
                break;  // Empty after deduplication → No Data
            }
            accumulated.addAll(rawTxns);
            int firstOpNum = Integer.parseInt(rawTxns.get(0).getNumberOfTrans());
            nextCursor = rawTxns.get(0).getNumberOfTrans();
            continuation = "S";
            finope = firstOpNum;
        }

        // After sorting by time in descending order
        accumulated.sort((a, b) -> {
            int dateCompare = b.getDateStr().compareTo(a.getDateStr());
            if (dateCompare != 0) return dateCompare;

            if (a.getNumberOfTrans() != null && b.getNumberOfTrans() != null) {
                return Integer.compare(
                        Integer.parseInt(b.getNumberOfTrans()),
                        Integer.parseInt(a.getNumberOfTrans()));
            }
            return 0;
        });

        // Take the first pageSize records.
        if (accumulated.size() > pageSize) {
            accumulated = accumulated.subList(0, pageSize);
//            nextCursor = String.valueOf(Integer.parseInt(accumulated.getLast().getNumberOfTrans()));
            nextCursor = accumulated.getLast().getNumberOfTrans();
            hasMoreData = true;

        }

        accumulated.forEach(a ->{
            Bgnc400iRequest bgReq = buildBgnc400iRequest(accountId18, a.getCurrency(), a.getNumberOfTrans());
            Bgnc400iResponse resp = accountApi.queryTransactionDetail(bgReq);
            if (resp == null) throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);

            var out = resp.getDfhcommarea().getQxec5002().getE5002Output();

            if (out == null) throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);

            if (!"00".equals(out.getE5002ReturnCode())) {
                log.warn("BGNC401 non-00 return code: code={}, msg={}", out.getE5002ReturnCode(), out.getE5002AppErrMsg());
            }

            parseBgnc400OutputMsg(a, out.getE5002OutputMsg());
        });

        log.info("TODAY branch: bgnc401Calls={}, accumulated={}, hasMoreData={}, nextCursor={}",
                bgnc401CallCount, accumulated.size(), hasMoreData, nextCursor);
        return buildCursorResponse(req, accumulated, acctInfo, req.getCurrency(), hasMoreData, nextCursor);
    }

    private String getToDate() {
        if (dateFlag) {
            LambdaQueryWrapper<ConfigAll> queryWrapper = Wrappers.lambdaQuery();
            queryWrapper.eq(ConfigAll::getPropId, HOST_DATE);
            ConfigAll entity = configAllMapper.selectOne(queryWrapper);
            if (Objects.nonNull(entity) && StringUtils.hasText(entity.getPropValue())) {
                return LocalDate.parse(entity.getPropValue(), DateTimeFormatter.ofPattern("yyyyMMdd"))
                        .format(DateTimeFormatter.ISO_LOCAL_DATE);
            }
        }
        return LocalDate.now().format(DateTimeFormatter.ISO_LOCAL_DATE);
    }

    private Bgnc400iRequest buildBgnc400iRequest(String accountId18, String currency,String numberOfTrans){
        Bgnc400iRequest req = new Bgnc400iRequest();
        DfhcommareaReq400i dfh = new DfhcommareaReq400i();
        Qxec5002Req400i q = new Qxec5002Req400i();

        E5002Input400i input = new E5002Input400i();
        input.setE5002OriSysCod("BGDP13-051HTH001");
        input.setE5002SeqNumInp("");
        input.setE5002FlgCmmt("N");
        input.setE5002CodEntity("0015");
        input.setE5002User("CBSHTH3");
        input.setE5002CenterCode("0101471");
        input.setE5002CodTrns("B400");
        input.setE5002Pf("");
        input.setE5002Channel("40");

        Bgnc400iInput n400 = new Bgnc400iInput();
        n400.setN400iFiller("");
        n400.setN400iCacL(0);
        n400.setN400iCacA("");
        n400.setN400iCac(accountId18);
        n400.setN400iFccL(0);
        n400.setN400iFccA("");
        n400.setN400iFcc(currency);
        n400.setN400iNumOperationL(0);
        n400.setN400iNumOperationA("");
        n400.setN400iNumOperation(Integer.parseInt(numberOfTrans));
        n400.setN400iPaperL(0);
        n400.setN400iPaperA("");
        n400.setN400iPaper("N");

        input.setBgnc400i(n400);
        q.setE5002Input(input);
        dfh.setQxec5002(q);
        req.setDfhcommarea(dfh);
        return req;
    }

    /**
     * DATE_RANGE Branch：Query the DB batch historical transaction table (conventional pagination + SQL filtering).
     * <p>
     * Filter conditions (handled at the SQL level).：
     * - category：CREDIT_AMOUNT → CD_TXN_IND IN ('C','H')，DEBIT_AMOUNT → CD_TXN_IND = 'D'
     * - category：CHEQUE_NUMBER → CHEQUE_NO LIKE '%' || #{chequeNumber} || '%'
     * - minAmount/maxAmount：TXN_AMT
     * - description：SYS_NARRAT/TXN_REF1-3 LIKE
     */
    private TransactionEnquiryResponse handleDateRangeBranch(TransactionEnquiryRequest req, String accountId18, String currency, Eh7e0Output acctInfo) {

        int pageNum = Objects.nonNull(req.getPageNum()) ? req.getPageNum() : 1;
        int pageSize = Objects.nonNull(req.getPageSize()) ? req.getPageSize() : DEFAULT_PAGE_SIZE;

        req.setPageNum(pageNum);
        req.setPageSize(pageSize);

        validateDateRange(req);

        log.info("DATE_RANGE branch: acct={}, currency={}, fromDate={}, toDate={}, category={}, minAmount={}, maxAmount={}, description={}, chequeNumber={}, pageNum={}, pageSize={}",
                accountId18, currency, req.getFromDate(), req.getToDate(),
                req.getCategory(), req.getMinAmount(), req.getMaxAmount(), req.getDescription(), req.getChequeNumber(),
                pageNum, pageSize);

        Set<String> categories = Set.of("MST", "MCY");
        if (categories.contains(currency)) currency = "";

        Page<TransactionItem> page = new Page<>(pageNum, pageSize);
        IPage<TransactionItem> pageResult = batchTxnHistoryMapper.selectBatchTxnHistoryByPage(
                page,
                accountId18, currency, req.getFromDate(), req.getToDate(),
                req.getCategory(), req.getMinAmount(), req.getMaxAmount(), req.getDescription(), req.getChequeNumber());

        List<TransactionItem> txns = pageResult.getRecords();
        txns.forEach(t -> {
            t.setDescription(t.getDescription().trim());
            t.setTxnRef1(t.getTxnRef1().trim());
            t.setTxnRef2(t.getTxnRef2().trim());
            t.setTxnRef3(t.getTxnRef3().trim());
        });

        int total = (int) pageResult.getTotal();
        int totalPages = (int) pageResult.getPages();
        return buildPageResponse(req, txns, acctInfo, req.getCurrency(), pageNum, pageSize, total, totalPages);
    }

    /**
     * DATE_RANGE Branch：Build the response payload for conventional pagination.
     */
    private TransactionEnquiryResponse buildPageResponse(
            TransactionEnquiryRequest req, List<TransactionItem> txns,
            Eh7e0Output acctInfo, String queryCurrency,
            int pageNum, int pageSize, int total, int totalPages) {
        TransactionEnquiryResponse resp = new TransactionEnquiryResponse();
        resp.setResponseCode("000");
        resp.setResponseMessage("Success");
        resp.setAccountNumber(req.getAccountNumber());
        resp.setCurrency(queryCurrency);
        if (acctInfo != null) {
            resp.setAccountName(acctInfo.getEh7e0AccLongEnameO());
            resp.setAccountStatus(mapStatus(acctInfo));
        }

        TransactionEnquiryResponse.Pagination pg = new TransactionEnquiryResponse.Pagination();
        pg.setMode("PAGE");
        pg.setPageNum(pageNum);
        pg.setPageSize(pageSize);
        pg.setTotal(total);
        pg.setTotalPages(totalPages);
        pg.setHasMoreData(pageNum < totalPages);
        pg.setTransactions(txns);
        resp.setPagination(pg);
        return resp;
    }

    private Eh7e0Output queryAccountInfo(String accountId18) {
        // Construct the request message for BG9CH7E0.
        Bgech7e0Request req = buildBgech7e0Request(accountId18);
        Bgech7e0Response resp = accountApi.queryAccountInfo(req);

        if (resp == null || resp.getDfhcommarea() == null) return null;

        var out = resp.getDfhcommarea().getQaechcc().getBgech7e0().getEh7e0Output();

        if (out == null || !"00".equals(out.getEh7e0CodReturnO())) return null;

        return out;
    }

    private Bgech7e0Request buildBgech7e0Request(String acct18) {
        Bgech7e0Request req = new Bgech7e0Request();
        DfhcommareaReq7e0 dfh = new DfhcommareaReq7e0();

        // Use a fixed value for qaechcc.
        QaechccReq7e0 q = new QaechccReq7e0();
        q.setQaechccTypChannel("IN");
        q.setQaechccApplId("BG");
        q.setQaechccCollecName("BG9CH7E0");
        q.setQaechccCollecFunc("");
        q.setQaechccDateOp("");
        q.setQaechccCodEntity("0015");
        q.setQaechccCodBrn("");
        q.setQaechccCodTerm("");
        q.setQaechccCodUser("");
        q.setQaechccErrData("");
        q.setQaechccFrArea("");

        // Nested Object：Bgech7e0 → Eh7e0Record → Eh7e0Input
        Bgech7e0 b = new Bgech7e0();
        Eh7e0Record r = new Eh7e0Record();
        Eh7e0Input i = new Eh7e0Input();

        /**
         * Convert the 18-digit account number into the corresponding input parameters for BG9CH7E0
         * e.g.：001505216815038341 → entI=15, cenRegI=521, accI=6815038341
         */
        Eh7e0CacI c = new Eh7e0CacI();
        c.setEh7e0EntI(Integer.parseInt(acct18.substring(0, 4)));
        c.setEh7e0CenRegI(Integer.parseInt(acct18.substring(4, 8)));
        c.setEh7e0AccI(Long.parseLong(acct18.substring(8)));
        i.setEh7e0CacI(c);
        i.setEh7e0FccI("");

        r.setEh7e0Input(i);
        b.setEh7e0Record(r);
        q.setBgech7e0(b);
        dfh.setQaechcc(q);
        req.setDfhcommarea(dfh);
        return req;
    }

    private Bgnc401Request buildBgnc401Request(String acct18, String currency, String fromDate, String toDate,
                                               int numOp, String cont, int finope, String opcode) {
        Bgnc401Request req = new Bgnc401Request();
        DfhcommareaReq401 dfh = new DfhcommareaReq401();
        Qxec5002Req401 q = new Qxec5002Req401();

        // Use a fixed value for e5002
        E5002Input401 input = new E5002Input401();
        input.setE5002OriSysCod("BGDP13-050HTH001");
        input.setE5002SeqNumInp("");
        input.setE5002FlgCmmt("N");
        input.setE5002CodEntity("0015");
        input.setE5002User("CBSHTH2");
        input.setE5002CenterCode("0101471");
        input.setE5002CodTrns("B401");
        input.setE5002Pf("");
        input.setE5002Channel("40");
        // e5002EventValue is not used in the actual

        Bgnc401Input n401 = new Bgnc401Input();
        n401.setN401Cac(acct18);
        n401.setN401Fcc(currency != null ? currency : "");
        n401.setN401DatSince(fromDate != null ? fromDate : "");
        n401.setN401DatUntil(toDate != null ? toDate : "");
        n401.setN401NumOperation(numOp);
        // Continuation flag: "P" for the initial query (Position), "S" for subsequent queries (Subsequent).
        n401.setN401Continuation(cont);
        n401.setN401Finope(finope);
        // Operation code: Empty string ("") = query all operation codes (Tentative)
        n401.setN401Opcode(opcode != null ? opcode : "");

        input.setBgnc401(n401);
        q.setE5002Input(input);
        dfh.setQxec5002(q);
        req.setDfhcommarea(dfh);
        return req;
    }

    /**
     * Parse character data.
     * e5002OutputMsg — Hex → EBCDIC → Extract fixed-length records（29176） → Bgnc401o → TransactionItem
     */
    private List<TransactionItem> parseOutputMsg(String outputMsg) {
        if (outputMsg == null || outputMsg.trim().isEmpty()) return Collections.emptyList();

        List<Bgnc401o> bgnc401oList = Bgnc401OutputMsgParser.convertBgnc401oListFromHexString(outputMsg);

        List<TransactionItem> result = new ArrayList<>();
        for (Bgnc401o o : bgnc401oList) {
            TransactionItem item = new TransactionItem();
            item.setDateStr(o.getN401oDatOperation());
            item.setTime(o.getN401oTimOperation());
            item.setCurrency(o.getN401oAcCcy());
            item.setNumberOfTrans(o.getN401oNumOpe());
            item.setDescription(o.getN401oSmallalp() + " " + o.getN401oSctxDesc());

            // classify：debit/credit
            BigDecimal amt = o.getN401oAmt();
            String txnType = opcodeMapping.toTransactionType(o.getN401oOpcode(), amt);
            item.setTransactionType(txnType);
            item.setOpcode(o.getN401oOpcode());
            if ("D".equals(txnType)) {
                item.setDebitAmount(amt.abs());
            } else {
                item.setCreditAmount(amt);
            }
            result.add(item);
        }
        return result;
    }

    private void parseBgnc400OutputMsg(TransactionItem item, String outputMsg) {
        if (outputMsg == null || outputMsg.trim().isEmpty()) {
            log.info("parseBgnc400OutputMsg: outputMsg={}", outputMsg);
        } else {
            bgnc4002 bgnc4002 = Bgnc400OutputMsgParser.convertbgnc4002ListFromHexString(outputMsg).getFirst();
            item.setDescription(bgnc4002.getN4002Bigalp());
            item.setTxnRef1(bgnc4002.getN4002Reference1());
            item.setTxnRef2(bgnc4002.getN4002Reference2());
            item.setTxnRef3(bgnc4002.getN4002Reference3());
        }
    }

    /**
     * Construct the response payload for cursor-based pagination.
     */
    private TransactionEnquiryResponse buildCursorResponse(
            TransactionEnquiryRequest req, List<TransactionItem> txns,
            Eh7e0Output acctInfo, String queryCurrency,
            boolean hasMoreData, String nextCursor) {
        TransactionEnquiryResponse resp = new TransactionEnquiryResponse();
        resp.setResponseCode("000");
        resp.setResponseMessage("Success");
        resp.setAccountNumber(req.getAccountNumber());
        resp.setCurrency(queryCurrency);
        if (acctInfo != null) {
            resp.setAccountName(acctInfo.getEh7e0AccLongEnameO());
            resp.setAccountStatus(mapStatus(acctInfo));
        }

        TransactionEnquiryResponse.Pagination pg = new TransactionEnquiryResponse.Pagination();
        pg.setMode("CURSOR");
        pg.setHasMoreData(hasMoreData);
        pg.setNextCursor(nextCursor);
        pg.setPageSize(txns.size());
        pg.setTransactions(txns);
        resp.setPagination(pg);
        return resp;
    }

    /**
     * Parameter validation (account number required, format validation, and mandatory transactionPeriod).
     */
    private void validateRequest(TransactionEnquiryRequest req) {
        if (req == null || req.getAccountNumber() == null || req.getAccountNumber().trim().isEmpty())
            throw new ParameterException(HTHSupportErrorMapping.MANDATORY_PARAM_MISSING_EXCEPTION);

        if (!req.getAccountNumber().matches(ACCT_FMT_REGEX))
            throw new ParameterException(HTHSupportErrorMapping.INVALID_ACCOUNT_LENGTH_EXCEPTION);

        if (StringUtils.hasText(req.getAccountType())) {
            String accountType = req.getAccountType().trim().toUpperCase();
            try {
                AccountProductType.fromValue(accountType);
            } catch (IllegalArgumentException ex) {
                throw new ParameterException(HTHSupportErrorMapping.INVALID_ACCOUNT_TYPE_EXCEPTION);
            }
            req.setAccountType(accountType);
        }

        if (req.getTransactionPeriod() == null || req.getTransactionPeriod().trim().isEmpty())
            throw new ParameterException(HTHSupportErrorMapping.INVALID_TRANSACTION_PERIOD_EXCEPTION);


        if (!"TODAY".equals(req.getTransactionPeriod()) && !"DATE_RANGE".equals(req.getTransactionPeriod()))
            throw new ParameterException(HTHSupportErrorMapping.INVALID_TRANSACTION_PERIOD_EXCEPTION);
    }

    /**
     * Date Range Validation (performed only when transactionPeriod = DATE_RANGE)
     * 1. fromDate and toDate must both be provided.
     * 2. fromDate must not be later than toDate.
     * 3. Both fromDate and toDate must fall within the two-year period preceding the current date.
     * 4. toDate must not include the current date, as the DATE_RANGE branch is used only for historical transactions.
     * Transactions for the current day should be queried using the TODAY branch.
     */
    private void validateDateRange(TransactionEnquiryRequest req) {

        if (req.getFromDate() == null || req.getFromDate().trim().isEmpty() || req.getToDate() == null || req.getToDate().trim().isEmpty())
            throw new ParameterException(HTHSupportErrorMapping.MANDATORY_PARAM_EMPTY_EXCEPTION);

        if (!isValidDate(req.getFromDate()) || !isValidDate(req.getToDate()))
            throw new ParameterException(HTHSupportErrorMapping.INVALID_DATE_FORMAT_EXCEPTION);

        LocalDate from = LocalDate.parse(req.getFromDate());
        LocalDate to = LocalDate.parse(req.getToDate());

        LocalDate today = LocalDate.parse(getToDate());
        log.info("PROP_ID :{},PROP_VALUE :{}", HOST_DATE, today.format(DateTimeFormatter.ISO_LOCAL_DATE));
        LocalDate twoYearsAgo = today.minusYears(2);

        if (from.isBefore(twoYearsAgo) || to.isBefore(twoYearsAgo))
            throw new ParameterException(HTHSupportErrorMapping.DATE_RANGE_EXCEEDS_TWO_YEARS_EXCEPTION);
        if (from.isAfter(to))
            throw new ParameterException(HTHSupportErrorMapping.INVALID_DATE_RANGE_EXCEPTION);
        if (!to.isBefore(today))
            throw new ParameterException(HTHSupportErrorMapping.INVALID_DATE_RANGE_EXCEPTION);
        if (to.isAfter(from.plusDays(60))) {
            throw new ParameterException(HTHSupportErrorMapping.DATE_RANGE_EXCEEDS_60_DAYS_EXCEPTION);
        }

        if ("DEBIT_AMT".equalsIgnoreCase(req.getCategory()) || "CREDIT_AMT".equalsIgnoreCase(req.getCategory())) {
            // Please enter from amount
            if (Objects.isNull(req.getMinAmount()))
                throw new ParameterException(HTHSupportErrorMapping.MANDATORY_FROM_AMOUNT_EXCEPTION);
            // Please enter to amount
            if (Objects.isNull(req.getMaxAmount()))
                throw new ParameterException(HTHSupportErrorMapping.MANDATORY_TO_AMOUNT_EXCEPTION);
            if (req.getMinAmount().compareTo(BigDecimal.ZERO) <= 0)
                throw new ParameterException(HTHSupportErrorMapping.AMOUNT_POSITIVE_EXCEPTION);
            if (req.getMaxAmount().compareTo(BigDecimal.ZERO) <= 0)
                throw new ParameterException(HTHSupportErrorMapping.AMOUNT_POSITIVE_EXCEPTION);
            // The "From Amount" should be less than the "To Amount"
            if (req.getMinAmount().compareTo(req.getMaxAmount()) > 0)
                throw new ParameterException(HTHSupportErrorMapping.INVALID_AMOUNT_RANGE_EXCEPTION);
        }

        if ("CHEQUE_NO".equalsIgnoreCase(req.getCategory())) {
            // Please enter cheque number
            if (!StringUtils.hasText(req.getChequeNumber()))
                throw new ParameterException(HTHSupportErrorMapping.MANDATORY_CHEQUE_NUMBER_EXCEPTION);
            // Please enter a cheque number of up to 6 digits.
            if (!req.getChequeNumber().matches(CHEQUE_NO_REGEX))
                throw new ParameterException(HTHSupportErrorMapping.INVALID_CHEQUE_NUMBER_FORMAT_EXCEPTION);
        }

        if ("DESC".equalsIgnoreCase(req.getCategory())) {
            // Please enter transaction description
            if (!StringUtils.hasText(req.getDescription()))
                throw new ParameterException(HTHSupportErrorMapping.MANDATORY_TRANSACTION_DESCRIPTION_EXCEPTION);
        }

        if (req.getPageNum() < 1) {
            throw new ParameterException(HTHSupportErrorMapping.INVALID_PAGE_NO);
        }

        if (req.getPageSize() < 1 || req.getPageSize() > DEFAULT_PAGE_SIZE) {
            throw new ParameterException(HTHSupportErrorMapping.INVALID_PAGE_SIZE);
        }
    }

    private String mapStatus(Eh7e0Output info) {
        if ("C".equalsIgnoreCase(info.getEh7e0FlgStatusO())) return "CLOSED";
        if ("Y".equalsIgnoreCase(info.getEh7e0FlgDormantO())) return "DORMANT";
        return "ACTIVE";
    }

    public boolean isValidDate(String date) {
        DateTimeFormatter formatter = DateTimeFormatter
                .ofPattern("uuuu-MM-dd")
                .withResolverStyle(ResolverStyle.STRICT);
        try {
            LocalDate.parse(date, formatter);
            return true;
        } catch (DateTimeParseException e) {
            return false;
        }
    }

    /**
     * Unify cursor-based transaction history queries.
     * path：/account/v1/transaction-inquiry
     *
     * Routing logic (the main method handles routing and data consolidation):
     *   - toDate > today ： An exception has already been thrown in validateInquiryRequest.
     *   - toDate < today ： Invoke only the DATE_RANGE branch for the period from fromDate to toDate, and return the result directly.
     *   - toDate == today ： Consolidate the TODAY and DATE_RANGE results:
     *       If the cursor is empty ： Invoke the TODAY branch first
     *         TODAY results >= pageSize ： Return the result directly, set nextCursor to finope, and cache BG3 as the cursor source.
     *         TODAY results < pageSize ： Invoke the DATE_RANGE branch to retrieve additional data for the period from fromDate to today minus one day.
     *           Merge the transactions, set nextCursor to ALNOVA_TXN_REF_NO, and cache DB as the cursor source.
     *       If the cursor is not empty ： retrieve the cursor source from the Spring Cache
     *         BG3 ： Invoke the TODAY branch first, using the cursor as finope, and follow the same logic as the initial request.
     *         DB  ： The TODAY data has already been exhausted. Invoke only the DATE_RANGE branch, using the cursor as lastAlnovaRefNo.
     *         Cache miss ： Try the BG3 branch first. If no data is returned, fall back to the DB branch for fault tolerance.
     */
    public TransactionInquiryResponse inquireTransactions(TransactionInquiryRequest request) {
        if (request == null) {
            throw new ParameterException(HTHSupportErrorMapping.MANDATORY_PARAM_MISSING_EXCEPTION);
        }

        LocalDate businessDate = validateInquiryRequest(request);
        log.info("inquireTransactions: request = {}", request.toString());

        // Convert the 14- or 15-digit customer account number to an 18-digit internal account number for the BG3 API.
        String partyId = partyResolver.resolvePartyId();
        List<AccountInfoDto> accountInfoDtoList = partyAccountMapper.selectAccountInfo(partyId, request.getAccountNumber(), null);
        if (CollectionUtils.isEmpty(accountInfoDtoList)) {
            throw new ServiceException(HTHSupportErrorMapping.ACCOUNT_NOT_FOUND_EXCEPTION);
        }

        // Option D: Iterate all returned records, validate accountType and currency against each,
        // and throw an error if multiple records match.
        String requestedAccountType = request.getAccountType();
        String requestedCurrency = request.getCurrency();
        boolean isAccountTypeProvided = StringUtils.hasText(requestedAccountType);
        boolean isCurrencyProvided = StringUtils.hasText(requestedCurrency);

        List<AccountInfoDto> matchedAccounts = new ArrayList<>();

        if (!isAccountTypeProvided && !isCurrencyProvided) {
            // No optional filters provided: use all records.
            matchedAccounts = accountInfoDtoList;
        } else {
            // Iterate all records and validate each against the requested filters.
            for (AccountInfoDto accountInfoDto : accountInfoDtoList) {
                String accountId18 = accountInfoDto.getAccountId();
                Eh7e0Output acctInfo = queryAccountInfo(accountId18);
                if (acctInfo == null) {
                    continue;
                }

                String actualAccountType = acctInfo.getEh7e0CodProductO();
                String actualCurrency = acctInfo.getEh7e0FccO();

                boolean typeMatches = true;
                if (isAccountTypeProvided) {
                    // Normalize to uppercase for consistent comparison
                    String normalizedRequestedType = requestedAccountType.trim().toUpperCase();
                    
                    // Convert 3-letter account type to enum directly (not 4-digit product code)
                    AccountProductType requestedProductTypeEnum;
                    try {
                        requestedProductTypeEnum = AccountProductType.fromValue(normalizedRequestedType);
                    } catch (IllegalArgumentException e) {
                        throw new ParameterException(HTHSupportErrorMapping.INVALID_ACCOUNT_TYPE_EXCEPTION);
                    }
                    
                    // actualAccountType from BG3 is a comma-separated list of 4-digit product codes (e.g., "4040,4050,6802")
                    // containsProductType checks if the account's product codes match the requested type
                    typeMatches = AccountProductType.containsProductType(actualAccountType, requestedProductTypeEnum);
                }

                boolean currencyMatches = !isCurrencyProvided || isCurrencyMatch(actualCurrency,accountInfoDto,requestedCurrency);

                if (typeMatches && currencyMatches) {
                    matchedAccounts.add(accountInfoDto);
                }
            }

            // If no records match, determine the appropriate error based on which filters failed.
            if (matchedAccounts.isEmpty()) {
                // Re-validate to determine the error type.
                // Check if any record matches accountType (regardless of currency).
                boolean anyTypeMatch = false;
                boolean anyCurrencyMatch = false;
                for (AccountInfoDto accountInfoDto : accountInfoDtoList) {
                    Eh7e0Output acctInfo = queryAccountInfo(accountInfoDto.getAccountId());
                    if (acctInfo == null) {
                        continue;
                    }
                    String actualAccountType = acctInfo.getEh7e0CodProductO();
                    String actualCurrency = acctInfo.getEh7e0FccO();

                    if (isAccountTypeProvided) {
                        String normalizedRequestedType = requestedAccountType.trim().toUpperCase();
                        AccountProductType requestedProductTypeEnum;
                        try {
                            requestedProductTypeEnum = AccountProductType.fromValue(normalizedRequestedType);
                        } catch (IllegalArgumentException e) {
                            // Invalid account type - should have been caught earlier, but handle gracefully
                            continue;
                        }
                        if (AccountProductType.containsProductType(actualAccountType, requestedProductTypeEnum)) {
                            anyTypeMatch = true;
                        }
                    }
                    if (isCurrencyProvided && isCurrencyMatch(actualCurrency,accountInfoDto,requestedCurrency)) {
                        anyCurrencyMatch = true;
                    }
                }

                if (isAccountTypeProvided && isCurrencyProvided && !anyTypeMatch && !anyCurrencyMatch) {
                    throw new ServiceException(HTHSupportErrorMapping.WITHDRAWAL_ACCOUNT_TYPE_AND_CURRENCY_MISMATCH_EXCEPTION); // AC5
                } else if (isAccountTypeProvided && !anyTypeMatch) {
                    throw new ServiceException(HTHSupportErrorMapping.WITHDRAWAL_ACCOUNT_TYPE_MISMATCH_EXCEPTION); // AC3
                } else if (isCurrencyProvided && !anyCurrencyMatch) {
                    throw new ServiceException(HTHSupportErrorMapping.WITHDRAWAL_ACCOUNT_CURRENCY_NOT_SUPPORTED_EXCEPTION); // AC4
                } else {
                    // Fallback: no match found but couldn't determine specific error.
                    throw new ServiceException(HTHSupportErrorMapping.ACCOUNT_NOT_FOUND_EXCEPTION);
                }
            }

            // Multiple matched accounts are allowed - query transaction history for all of them.
        }

        String incoming = request.getCursor();
        if ((!StringUtils.hasLength(incoming) || incoming.startsWith("9"))
                && LocalDate.parse(request.getToDate()).isBefore(businessDate.minusDays(1))) {
            TransactionInquiryResponse historical = historicalPage(partyId, request, matchedAccounts);
            if (historical != null) return historical;
        }

        // Collect transaction history from all matched accounts.
        // When filters were applied, matchedAccounts contains all accounts that passed validation.
        // When no filters were applied, matchedAccounts contains all accounts from selectAccountInfo.
        List<TransactionItem> allTransactions = new ArrayList<>();
        Eh7e0Output firstAcctInfo = null;
        String effectiveCurrency = request.getCurrency();
        boolean hasMoreData = false;
        String nextCursor = null;
        
        for (AccountInfoDto accountInfoDto : matchedAccounts) {
            String accountId18 = accountInfoDto.getAccountId();
            Eh7e0Output acctInfo = queryAccountInfo(accountId18);
            if (acctInfo == null) {
                continue;
            }
            
            if (firstAcctInfo == null) {
                firstAcctInfo = acctInfo;
            }
            
            // Query transactions for this account
            String queryCurrency = effectiveCurrency;
            if (queryCurrency == null || queryCurrency.trim().isEmpty()) {
                queryCurrency = acctInfo.getEh7e0FccO();
            }
            
            // Check the current date
            LocalDate todayLocalDate = businessDate;
            String today = todayLocalDate.format(DateTimeFormatter.ISO_LOCAL_DATE);
            LocalDate yesterday = todayLocalDate.minusDays(1);
            String yesterdayStr = yesterday.format(DateTimeFormatter.ISO_LOCAL_DATE);
            LocalDate toDate = LocalDate.parse(request.getToDate());
            boolean isToday = toDate.isEqual(todayLocalDate);
            boolean needTodayAndDb = toDate.isBefore(yesterday);
            
            String cursor = request.getCursor();
            String dbToDate;
            if (!isToday && !needTodayAndDb) {
                dbToDate = yesterday.minusDays(1).format(DateTimeFormatter.ISO_LOCAL_DATE);
            } else {
                dbToDate = todayLocalDate.minusDays(2).format(DateTimeFormatter.ISO_LOCAL_DATE);
            }
            
            // Query transactions based on date range
            List<TransactionItem> accountTransactions;
            if (needTodayAndDb) {
                // DATE_RANGE branch only
                Long lastAlnovaRefNo = null;
                if (cursor != null && !cursor.isEmpty()) {
                    lastAlnovaRefNo = Long.parseLong(cursor);
                }
                TransactionInquiryResponse dbResp = handleDateRangeBranchForInquiry(
                        partyId, request, accountId18, queryCurrency, acctInfo,
                        request.getFromDate(), request.getToDate(), request.getPageSize(), lastAlnovaRefNo);
                accountTransactions = dbResp.getPagination().getTransactions();
                hasMoreData = dbResp.getPagination().getHasMoreData();
                nextCursor = dbResp.getPagination().getNextCursor();
            } else if (cursor == null || cursor.isEmpty()) {
                // Initial query: TODAY-first logic
                TransactionInquiryResponse todayResp = handleTodayFirst(partyId, isToday, request, accountId18, queryCurrency,
                        acctInfo, today, request.getPageSize(), dbToDate, null);
                accountTransactions = todayResp.getPagination().getTransactions();
                hasMoreData = todayResp.getPagination().getHasMoreData();
                nextCursor = todayResp.getPagination().getNextCursor();
            } else {
                // Paginated query: use cursor
                String cursorSource = opcodeMapping.getCursorSource(partyId, request.getAccountNumber(), accountId18, queryCurrency, cursor);
                if (CURSOR_SOURCE_DB.equals(cursorSource)) {
                    Long lastAlnovaRefNo = Long.parseLong(cursor);
                    TransactionInquiryResponse dbResp = handleDateRangeBranchForInquiry(
                            partyId, request, accountId18, queryCurrency, acctInfo,
                            request.getFromDate(), dbToDate, request.getPageSize(), lastAlnovaRefNo);
                    accountTransactions = dbResp.getPagination().getTransactions();
                    hasMoreData = dbResp.getPagination().getHasMoreData();
                    nextCursor = dbResp.getPagination().getNextCursor();
                } else if (CURSOR_SOURCE_BG3.equals(cursorSource)) {
                    Integer finope = Integer.parseInt(cursor);
                    TransactionInquiryResponse todayResp = handleTodayFirst(partyId, isToday, request, accountId18, queryCurrency,
                            acctInfo, today, request.getPageSize(), dbToDate, finope);
                    accountTransactions = todayResp.getPagination().getTransactions();
                    hasMoreData = todayResp.getPagination().getHasMoreData();
                    nextCursor = todayResp.getPagination().getNextCursor();
                } else {
                    // Cache miss: try BG3 first
                    Integer finope = Integer.parseInt(cursor);
                    TransactionInquiryResponse todayResp = handleTodayBranchForInquiry(request, accountId18, queryCurrency, 
                            acctInfo, yesterdayStr, today, request.getPageSize(), finope);
                    if (todayResp == null || todayResp.getPagination().getTransactions().isEmpty()) {
                        Long lastAlnovaRefNo = Long.parseLong(cursor);
                        TransactionInquiryResponse dbResp = handleDateRangeBranchForInquiry(
                                partyId, request, accountId18, queryCurrency, acctInfo,
                                request.getFromDate(), dbToDate, request.getPageSize(), lastAlnovaRefNo);
                        accountTransactions = dbResp.getPagination().getTransactions();
                        hasMoreData = dbResp.getPagination().getHasMoreData();
                        nextCursor = dbResp.getPagination().getNextCursor();
                    } else {
                        todayResp = supplementTransactionResults(partyId, request, accountId18, queryCurrency, acctInfo,
                                today, request.getPageSize(), dbToDate, finope, todayResp);
                        accountTransactions = todayResp.getPagination().getTransactions();
                        hasMoreData = todayResp.getPagination().getHasMoreData();
                        nextCursor = todayResp.getPagination().getNextCursor();
                    }
                }
            }
            
            allTransactions.addAll(accountTransactions);
        }
        
        // Sort all transactions by date/time (descending order)
        allTransactions.sort((a, b) -> {
            if (a.getDateStr() == null && b.getDateStr() == null) return 0;
            if (a.getDateStr() == null) return 1;
            if (b.getDateStr() == null) return -1;
            // Compare date first, then time for proper ordering
            int dateCompare = b.getDateStr().compareTo(a.getDateStr());
            if (dateCompare != 0) return dateCompare;
            return b.getTime().compareTo(a.getTime());
        });
        
        // Apply pagination to the consolidated results
        int pageSize = request.getPageSize();
        int totalCount = allTransactions.size();
        int fromIndex = 0;
        int toIndex = Math.min(pageSize, totalCount);
        
        List<TransactionItem> pagedTransactions = allTransactions.subList(fromIndex, toIndex);
        if (totalCount > pageSize) {
            hasMoreData = true;
        }
        
        // Build and return the consolidated response
        return buildInquiryResponse(request, pagedTransactions, firstAcctInfo, effectiveCurrency, hasMoreData, nextCursor);
    }

    private record ChildRow(int child, TransactionItem item) {}

    private TransactionInquiryResponse historicalPage(String partyId, TransactionInquiryRequest req,
                                                      List<AccountInfoDto> matches) {
        // The map fixes child order for equal timestamps and coalesces duplicate permission rows.
        SortedMap<String, String> currencies = new TreeMap<>();
        Eh7e0Output first = null;
        for (AccountInfoDto match : matches) {
            String id = match.getAccountId();
            if (currencies.containsKey(id)) continue;
            Eh7e0Output info = queryAccountInfo(id);
            if (info == null) continue;
            if (first == null) first = info;
            String ccy = StringUtils.hasText(req.getCurrency()) ? req.getCurrency() : info.getEh7e0FccO();
            if (!StringUtils.hasText(ccy)) throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);
            currencies.put(id, "MST".equals(ccy) || "MCY".equals(ccy) ? "" : ccy);
        }

        if (currencies.isEmpty()) {
            return buildInquiryResponse(req, List.of(), null, req.getCurrency(), false, null);
        }
        List<String> accounts = List.copyOf(currencies.keySet());
        String scope = "history:" + Arrays.asList(partyId, req.getAccountNumber(), req.getAccountType(),
                req.getCurrency(), req.getFromDate(), req.getToDate(), currencies) + ":";
        long[] offsets = new long[accounts.size()];
        if (StringUtils.hasLength(req.getCursor())) {
            String saved = historyCache().get(scope + req.getCursor(), String.class);
            if (saved == null) {
                // An older client can still supply a genuine nine-digit ALNOVA reference.
                if (!batchTxnHistoryMapper.selectHistoricalReferences(accounts, req.getFromDate(), req.getToDate(),
                        req.getCursor(), req.getCursor()).isEmpty()) return null;
                throw new ParameterException(HTHSupportErrorMapping.CURSOR_NOT_FOUND_IN_HISTORY_EXCEPTION);
            }
            offsets = Arrays.stream(saved.split(",")).mapToLong(Long::parseLong).toArray();
        }

        int size = req.getPageSize();
        List<ChildRow> heads = new ArrayList<>();
        for (int child = 0; child < accounts.size(); child++) {
            String id = accounts.get(child);
            for (TransactionItem row : batchTxnHistoryMapper.selectChildHistorySlice(id, currencies.get(id),
                    req.getFromDate(), req.getToDate(), offsets[child], size + 1)) {
                heads.add(new ChildRow(child, row));
            }
        }
        // Stable sort preserves the child order and the SQL tie-breakers within each child.
        heads.sort(Comparator.comparing((ChildRow r) -> r.item().getDateStr(), Comparator.reverseOrder())
                .thenComparing(r -> Objects.toString(r.item().getTime(), "").replace(":", ""), Comparator.reverseOrder()));
        List<TransactionItem> page = new ArrayList<>();
        for (ChildRow row : heads.subList(0, Math.min(size, heads.size()))) {
            page.add(row.item());
            offsets[row.child()]++;
        }
        boolean more = heads.size() > size;
        String next = more ? saveHistoryCursor(scope, req, accounts, offsets, page.size()) : null;
        return buildInquiryResponse(req, page, first, req.getCurrency(), more, next);
    }

    private Cache historyCache() {
        return Objects.requireNonNull(cacheManager.getCache(CacheConfig.VARIABLE));
    }

    private String saveHistoryCursor(String scope, TransactionInquiryRequest req, List<String> accounts,
                                     long[] offsets, int delivered) {
        // Count down through unused numbers, starting immediately below the incoming continuation.
        // This assigns the same number to each delivered position as counting from the start of the query.
        int ceiling = 950_000_000 + Math.floorMod(scope.hashCode(), 50_000_000);
        int candidate = StringUtils.hasLength(req.getCursor()) ? Integer.parseInt(req.getCursor()) - 1 : ceiling;
        Cache cache = historyCache();
        while (candidate >= MIN_HISTORY_CURSOR) {
            int high = candidate + Math.floorMod(ceiling - candidate, HISTORY_CURSOR_BLOCK_SIZE);
            int low = Math.max(MIN_HISTORY_CURSOR, high - HISTORY_CURSOR_BLOCK_SIZE + 1);
            Set<String> occupied = cache.get(scope + "refs:" + high, () -> new HashSet<>(
                    batchTxnHistoryMapper.selectHistoricalReferences(accounts, req.getFromDate(), req.getToDate(),
                            Integer.toString(low), Integer.toString(high))));
            for (; candidate >= low; candidate--) {
                String cursor = Integer.toString(candidate);
                if (occupied.contains(cursor)) continue;
                delivered--;
                if (delivered == 0) {
                    String state = Arrays.stream(offsets).mapToObj(Long::toString).collect(Collectors.joining(","));
                    cache.put(scope + cursor, state);
                    return cursor;
                }
            }
        }
        throw new IllegalStateException("Historical cursor space exhausted");
    }

    private boolean isCurrencyMatch(String actualCurrency, AccountInfoDto accountInfoDto, String requestedCurrency) {
        if (Objects.equals("MCY",actualCurrency)){
            return accountInfoDto.getProductCurrency().contains(requestedCurrency);
        }else {
            return actualCurrency.equalsIgnoreCase(requestedCurrency);
        }
    }

    /**
     * TODAY-first query logic for both initial and paginated requests: Invoke the TODAY branch first.
     * If fewer than pageSize results are returned, retrieve additional results from the DATE_RANGE branch.
     */
    private TransactionInquiryResponse handleTodayFirst(String partyId, boolean isToday, TransactionInquiryRequest req, String accountId18, String queryCurrency,
                                                        Eh7e0Output acctInfo, String today, int pageSize, String dbToDate, Integer finope) {

//        TransactionInquiryResponse todayResp = handleTodayBranchForInquiry(req, accountId18, queryCurrency, acctInfo, today, pageSize, finope);
        String bg3FromDate = isToday ? LocalDate.parse(today).minusDays(1).format(DateTimeFormatter.ISO_LOCAL_DATE) : today;
        TransactionInquiryResponse todayResp = handleTodayBranchForInquiry(req, accountId18, queryCurrency, acctInfo, bg3FromDate, today, pageSize, finope);

        LocalDate fromDate = LocalDate.parse(req.getFromDate());
        LocalDate toDate = LocalDate.parse(req.getToDate());
        boolean needTodayAndDb = fromDate.isEqual(toDate);
        if (needTodayAndDb) return todayResp;

        return supplementTransactionResults(partyId, req, accountId18, queryCurrency, acctInfo, today, pageSize, dbToDate, finope, todayResp);
    }

    private TransactionInquiryResponse supplementTransactionResults(String partyId, TransactionInquiryRequest req, String accountId18, String queryCurrency,
                                                                    Eh7e0Output acctInfo, String today, int pageSize, String dbToDate, Integer finope, TransactionInquiryResponse todayResp) {

        List<TransactionItem> todayTxns = todayResp.getPagination().getTransactions();

        if (todayTxns.size() >= pageSize) {
            String nextCursor = todayResp.getPagination().getNextCursor();
            if (StringUtils.hasText(nextCursor))
                opcodeMapping.putCursorSource(partyId, req.getAccountNumber(), accountId18, queryCurrency, nextCursor, CURSOR_SOURCE_BG3);
            log.info("TODAY satisfied full page: count={}, nextCursor={}", todayTxns.size(), nextCursor);
            return todayResp;
        }
        /*
         * The TODAY results are insufficient, so retrieve additional results from the DATE_RANGE
         * branch for the period from fromDate to today minus one day.
         */
        int remaining = pageSize - todayTxns.size();
        log.info("TODAY returned {}, need {} more from DB ({}~{})", todayTxns.size(), remaining, req.getFromDate(), dbToDate);

        TransactionInquiryResponse dbResp = handleDateRangeBranchForInquiry(partyId, req, accountId18, queryCurrency, acctInfo,
                req.getFromDate(), dbToDate, remaining, null);

        // Merge the transactions, using hasMoreData and nextCursor from the DB response.
        List<TransactionItem> mergedTxns = new ArrayList<>(todayTxns);
        mergedTxns.addAll(dbResp.getPagination().getTransactions());

        String nextCursor = dbResp.getPagination().getNextCursor();
        boolean hasMoreData = dbResp.getPagination().getHasMoreData();

        // Cache update: The nextCursor source is DB
        if (nextCursor != null) {
            opcodeMapping.putCursorSource(partyId, req.getAccountNumber(), accountId18, queryCurrency, nextCursor, CURSOR_SOURCE_DB);
        }

        return buildInquiryResponse(req, mergedTxns, acctInfo, req.getCurrency(), hasMoreData, nextCursor);

    }

    /**
     * TODAY branch: Query today's transactions from BG3 through iterative BGNC401 calls and BGNC400i detail retrieval.
     */
//    private TransactionInquiryResponse handleTodayBranchForInquiry(TransactionInquiryRequest req, String accountId18, String currency,
//            Eh7e0Output acctInfo, String today, int limit, Integer finope) {
    private TransactionInquiryResponse handleTodayBranchForInquiry(TransactionInquiryRequest req, String accountId18, String currency,
                                                                   Eh7e0Output acctInfo, String bg3FromDate, String bg3ToDate, int limit, Integer finope) {

        List<TransactionItem> accumulated = new ArrayList<>();
        int bgnc401CallCount = 0;
        String nextCursor = null;
        boolean hasMoreData = false;

        String continuation = "P";
        int currentFinope = 0;
        if (finope != null) {
            currentFinope = finope;
            continuation = "S";
        }

        // Iteratively invoke BGNC401 and accumulate results until the limit is reached.
        while (accumulated.size() < limit) {
            bgnc401CallCount++;
//            Bgnc401Request bgReq = buildBgnc401Request(accountId18, currency, today, today, 0, continuation, currentFinope, "");
            Bgnc401Request bgReq = buildBgnc401Request(accountId18, currency, bg3FromDate, bg3ToDate, 0, continuation, currentFinope, "");
            Bgnc401Response resp = accountApi.queryTransactionHistory(bgReq);

            if (resp == null) {
                throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);
            }

            var out = resp.getDfhcommarea().getQxec5002().getE5002Output();

            if (out == null) {
                throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);
            }

            if (!"00".equals(out.getE5002ReturnCode())) {
                log.warn("BGNC401 non-00 return code: code={}, msg={}", out.getE5002ReturnCode(), out.getE5002AppErrMsg());
            }

            List<TransactionItem> rawTxns = parseOutputMsg(out.getE5002OutputMsg());
            if (rawTxns.isEmpty()) {
                break;
            }

            // Deduplicate subsequent query results by filtering out records where numberOfTrans is greater than or equal to finope.
            if (currentFinope > 0) {
                int finalFinope = currentFinope;
                rawTxns = rawTxns.stream().filter(t -> t.getNumberOfTrans() == null || Integer.parseInt(t.getNumberOfTrans()) < finalFinope)
                        .collect(Collectors.toList());
            }
            if (rawTxns.isEmpty()) {
                break;
            }

            accumulated.addAll(rawTxns);
            int firstOpNum = Integer.parseInt(rawTxns.get(0).getNumberOfTrans());
            continuation = "S";
            currentFinope = firstOpNum;
        }

        accumulated.sort((a, b) -> {
            int dateCompare = b.getDateStr().compareTo(a.getDateStr());
            if (dateCompare != 0) return dateCompare;
            if (a.getNumberOfTrans() != null && b.getNumberOfTrans() != null) {
                return Integer.compare(
                        Integer.parseInt(b.getNumberOfTrans()),
                        Integer.parseInt(a.getNumberOfTrans()));
            }
            return 0;
        });

        if (accumulated.size() >= limit) {
            accumulated = accumulated.subList(0, limit);
            nextCursor = accumulated.getLast().getNumberOfTrans();
            hasMoreData = true;
        }

        if (accumulated.isEmpty()){
            buildInquiryResponse(req, new ArrayList<>(), acctInfo, req.getCurrency(), false, null);
        }

        // Invoke BGNC400i to retrieve the transaction details.
        accumulated.forEach(a -> {
            Bgnc400iRequest bgReq = buildBgnc400iRequest(accountId18, a.getCurrency(), a.getNumberOfTrans());
            Bgnc400iResponse resp = accountApi.queryTransactionDetail(bgReq);
            if (resp == null) {
                throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);
            }
            var out = resp.getDfhcommarea().getQxec5002().getE5002Output();
            if (out == null) {
                throw new ServiceException(HTHSupportErrorMapping.BG3_CALL_FAILED_EXCEPTION);
            }
            if (!"00".equals(out.getE5002ReturnCode())) {
                log.warn("BGNC400i non-00 return code: code={}, msg={}", out.getE5002ReturnCode(), out.getE5002AppErrMsg());
            }
            parseBgnc400OutputMsg(a, out.getE5002OutputMsg());
        });

        log.info("TODAY branch: bgnc401Calls={}, accumulated={}, hasMoreData={}, nextCursor={}",
                bgnc401CallCount, accumulated.size(), hasMoreData, nextCursor);

        return buildInquiryResponse(req, accumulated, acctInfo, req.getCurrency(), hasMoreData, nextCursor);
    }

    /**
     * DATE_RANGE branch: Query historical transaction records from the DB using cursor-based pagination.
     */
    private TransactionInquiryResponse handleDateRangeBranchForInquiry(String partyId, TransactionInquiryRequest req, String accountId18, String currency,
                                                                       Eh7e0Output acctInfo, String fromDate, String toDate, int limit, Long lastAlnovaRefNo) {

        log.info("DATE_RANGE branch: acct={}, currency={}, fromDate={}, toDate={}, lastAlnovaRefNo={}, limit={}",
                accountId18, currency, fromDate, toDate, lastAlnovaRefNo, limit);

        String queryCurrency = currency;
        Set<String> multiCurrencyCodes = Set.of("MST", "MCY");
        if (multiCurrencyCodes.contains(queryCurrency)) {
            queryCurrency = "";
        }

        List<TransactionItem> txns = batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(accountId18, queryCurrency, fromDate, toDate, lastAlnovaRefNo, limit);

        txns.forEach(t -> {
            if (t.getDescription() != null) t.setDescription(t.getDescription().trim());
            if (t.getTxnRef1() != null) t.setTxnRef1(t.getTxnRef1().trim());
            if (t.getTxnRef2() != null) t.setTxnRef2(t.getTxnRef2().trim());
            if (t.getTxnRef3() != null) t.setTxnRef3(t.getTxnRef3().trim());
        });

        boolean hasMoreData = false;
        String nextCursor = null;
        if (!txns.isEmpty()) {
            String numberOfTrans = txns.getLast().getNumberOfTrans();
            List<TransactionItem> transactionItems = batchTxnHistoryMapper.selectBatchTxnHistoryByCursor(accountId18, queryCurrency, fromDate, toDate, java.lang.Long.parseLong(numberOfTrans), limit);
            if (transactionItems.isEmpty()) {
                nextCursor = null;
            } else {
                nextCursor = numberOfTrans;
                hasMoreData = true;
            }
            if (StringUtils.hasText(nextCursor)) opcodeMapping.putCursorSource(partyId, req.getAccountNumber(), accountId18, currency, nextCursor, CURSOR_SOURCE_DB);
        }

        log.info("DATE_RANGE branch: resultCount={}, hasMoreData={}, nextCursor={}", txns.size(), hasMoreData, nextCursor);

        return buildInquiryResponse(req, txns, acctInfo, req.getCurrency(), hasMoreData, nextCursor);
    }

    /**
     * Build a unified response body for the new API.
     */
    private TransactionInquiryResponse buildInquiryResponse(TransactionInquiryRequest req, List<TransactionItem> txns,
            Eh7e0Output acctInfo, String queryCurrency,
            boolean hasMoreData, String nextCursor) {

        TransactionInquiryResponse resp = new TransactionInquiryResponse();
        resp.setResponseCode("000");
        resp.setResponseMessage("Success");
        resp.setAccountNumber(req.getAccountNumber());
        resp.setCurrency(queryCurrency);
        if (acctInfo != null) {
            resp.setAccountName(acctInfo.getEh7e0AccLongEnameO());
            resp.setAccountStatus(mapStatus(acctInfo));
        }

        TransactionInquiryResponse.Pagination pg = new TransactionInquiryResponse.Pagination();
        pg.setHasMoreData(hasMoreData);
        pg.setNextCursor(nextCursor);
        pg.setPageSize(txns.size());
        pg.setTransactions(txns);
        resp.setPagination(pg);
        return resp;
    }

    private LocalDate validateInquiryRequest(TransactionInquiryRequest req) {
        // accountNumber is required and must pass format validation.
        if (req == null || req.getAccountNumber() == null || req.getAccountNumber().trim().isEmpty()) {
            throw new ParameterException(HTHSupportErrorMapping.MANDATORY_PARAM_MISSING_EXCEPTION);
        }
        if (!req.getAccountNumber().matches(ACCT_FMT_REGEX)) {
            throw new ParameterException(HTHSupportErrorMapping.TRA_INVALID_ACCOUNT_FORMAT_EXCEPTION);
        }

        // accountType is optional. If provided, it must be a valid 3-letter account type code (CUR/SAV/TD/COL/SSA/AIO).
        if (StringUtils.hasText(req.getAccountType())) {
            String trimmedAccountType = req.getAccountType().trim().toUpperCase();
            if (!trimmedAccountType.matches(ACCT_TYPE_REGEX)) {
                throw new ParameterException(HTHSupportErrorMapping.INVALID_ACCOUNT_TYPE_EXCEPTION);
            }
            // Normalize to uppercase for consistent processing
            req.setAccountType(trimmedAccountType);
        }

        // fromDate / toDate is required
        if (!StringUtils.hasText(req.getFromDate()) || !StringUtils.hasText(req.getToDate())) {
            throw new ParameterException(HTHSupportErrorMapping.MANDATORY_PARAM_EMPTY_EXCEPTION);
        }

        if (!isValidDate(req.getFromDate()) || !isValidDate(req.getToDate()))
            throw new ParameterException(HTHSupportErrorMapping.INVALID_DATE_FORMAT_EXCEPTION);

        // Date format and range validation
        LocalDate from = LocalDate.parse(req.getFromDate());
        LocalDate to = LocalDate.parse(req.getToDate());
        LocalDate today = LocalDate.parse(getToDate());
        LocalDate twoYearsAgo = today.minusYears(2);

        if (from.isBefore(twoYearsAgo)) {
            throw new ParameterException(HTHSupportErrorMapping.DATE_RANGE_EXCEEDS_TWO_YEARS_EXCEPTION);
        }
        if (from.isAfter(to)) {
            throw new ParameterException(HTHSupportErrorMapping.INVALID_DATE_RANGE_EXCEPTION);
        }
        if (to.isAfter(today)) {
            throw new ParameterException(HTHSupportErrorMapping.INVALID_DATE_RANGE_EXCEPTION);
        }
        if (to.isAfter(from.plusDays(60))) {
            throw new ParameterException(HTHSupportErrorMapping.DATE_RANGE_EXCEEDS_60_DAYS_EXCEPTION);
        }

        int pageSize = req.getPageSize() != null ? req.getPageSize() : DEFAULT_PAGE_SIZE;
        if (pageSize < 1 || pageSize > DEFAULT_PAGE_SIZE) {
            throw new ParameterException(HTHSupportErrorMapping.INVALID_PAGE_SIZE);
        }
        req.setPageSize(pageSize);

        if (req.getCursor() != null && !req.getCursor().isEmpty()) {
            if (!req.getCursor().matches(CURSOR_REGEX)) {
                throw new ParameterException(HTHSupportErrorMapping.INVALID_CURSOR_FORMAT_EXCEPTION);
            }
        }
        return today;
    }

}