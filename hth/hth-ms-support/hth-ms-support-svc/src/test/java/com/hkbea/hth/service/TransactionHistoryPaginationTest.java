package com.hkbea.hth.service;

import com.hkbea.common.cache.CacheConfig;
import com.hkbea.common.exception.ParameterException;
import com.hkbea.hth.bg3.api.AccountApi;
import com.hkbea.hth.bg3.model.bg9ch7e0.response.Bgech7e0Response;
import com.hkbea.hth.bg3.model.bg9ch7e0.response.Eh7e0Output;
import com.hkbea.hth.config.OpcodeMapping;
import com.hkbea.hth.dto.AccountInfoDto;
import com.hkbea.hth.mapper.BatchTxnHistoryMapper;
import com.hkbea.hth.mapper.PartyAccountMapper;
import com.hkbea.hth.model.TransactionInquiryRequest;
import com.hkbea.hth.model.TransactionItem;
import com.hkbea.hth.service.payment.TransactionServiceImpl;
import com.hkbea.hth.utils.PartyResolver;
import org.apache.ibatis.builder.xml.XMLMapperBuilder;
import org.apache.ibatis.mapping.ParameterMapping;
import org.apache.ibatis.session.Configuration;
import org.junit.jupiter.api.BeforeEach;
import org.junit.jupiter.api.Test;
import org.mockito.ArgumentCaptor;
import org.springframework.cache.concurrent.ConcurrentMapCacheManager;

import java.time.LocalDate;
import java.time.LocalTime;
import java.time.format.DateTimeFormatter;
import java.util.ArrayList;
import java.util.Comparator;
import java.util.HashMap;
import java.util.HashSet;
import java.util.List;
import java.util.Map;
import java.util.stream.IntStream;

import static org.junit.jupiter.api.Assertions.*;
import static org.mockito.Mockito.*;

class TransactionHistoryPaginationTest {
    private static final String ACCOUNT = "00000000000001";
    private static final String A = "000000000000000001";
    private static final String B = "000000000000000002";
    private static final DateTimeFormatter TXN_TIME = DateTimeFormatter.ofPattern("HHmmss");
    private static final LocalDate DAY = LocalDate.now().minusDays(5);
    private final TransactionServiceImpl service = new TransactionServiceImpl();
    private final AccountApi bg = mock(AccountApi.class);
    private final PartyAccountMapper accounts = mock(PartyAccountMapper.class);
    private final ConcurrentMapCacheManager cache = new ConcurrentMapCacheManager(CacheConfig.VARIABLE);
    private final BatchTxnHistoryMapper history = mock(BatchTxnHistoryMapper.class);
    private record HistoryRow(int sequence, TransactionItem item) {}
    private final Map<String, List<HistoryRow>> rowsByChild = new HashMap<>();

    @BeforeEach
    void setUp() throws ReflectiveOperationException {
        when(history.selectChildHistorySlice(anyString(), eq("HKD"), eq(DAY.minusDays(2).toString()),
                eq(DAY.toString()), anyLong(), anyInt())).thenAnswer(call -> {
            String child = call.getArgument(0);
            long offset = call.getArgument(4);
            int limit = call.getArgument(5);
            // The mapper supplies an ordered slice per child. The service owns the merge and the offsets.
            return rowsByChild.getOrDefault(child, List.of()).stream()
                    .filter(row -> row.item().getCurrency().equals(call.getArgument(1)))
                    .sorted(Comparator.comparing((HistoryRow row) -> row.item().getDateStr(), Comparator.reverseOrder())
                            .thenComparing(row -> row.item().getTime(), Comparator.nullsLast(Comparator.reverseOrder()))
                            .thenComparingInt(HistoryRow::sequence))
                    .skip(offset).limit(limit).map(HistoryRow::item).toList();
        });
        var party = mock(PartyResolver.class);
        when(party.resolvePartyId()).thenReturn("test-party");
        var response = mock(Bgech7e0Response.class, RETURNS_DEEP_STUBS);
        var info = new Eh7e0Output();
        info.setEh7e0CodReturnO("00");
        info.setEh7e0CodProductO("4040");
        info.setEh7e0FccO("HKD");
        info.setEh7e0FlgStatusO("A");
        when(response.getDfhcommarea().getQaechcc().getBgech7e0().getEh7e0Output()).thenReturn(info);
        when(bg.queryAccountInfo(any())).thenReturn(response);
        setServiceField("cacheManager", cache);
        setServiceField("partyResolver", party);
        setServiceField("partyAccountMapper", accounts);
        setServiceField("batchTxnHistoryMapper", history);
        setServiceField("opcodeMapping", mock(OpcodeMapping.class));
        setServiceField("accountApi", bg);
        setServiceField("dateFlag", false);
    }

    private void setServiceField(String name, Object value) throws ReflectiveOperationException {
        var field = TransactionServiceImpl.class.getDeclaredField(name);
        field.setAccessible(true);
        field.set(service, value);
    }

    private void children(String... ids) {
        List<AccountInfoDto> matches = new ArrayList<>();
        for (String id : ids) {
            var account = new AccountInfoDto();
            account.setAccountId(id);
            matches.add(account);
        }
        when(accounts.selectAccountInfo("test-party", ACCOUNT, null)).thenReturn(matches);
    }

    private TransactionItem add(String child, String time, int ref, int sequence, String label) {
        return add(child, DAY, time, "%09d".formatted(ref), sequence, label, "HKD");
    }

    private TransactionItem add(String child, LocalDate date, String time, String ref, int sequence,
                                String label, String currency) {
        var row = new TransactionItem();
        row.setDateStr(date.toString());
        row.setTime(time == null ? null : LocalTime.parse(time, TXN_TIME).format(DateTimeFormatter.ISO_LOCAL_TIME));
        row.setNumberOfTrans(ref);
        row.setCurrency(currency);
        row.setTxnRef1(label);
        rowsByChild.computeIfAbsent(child, key -> new ArrayList<>()).add(new HistoryRow(sequence, row));
        return row;
    }

    private TransactionInquiryRequest request() {
        var req = new TransactionInquiryRequest();
        req.setAccountNumber(ACCOUNT);
        req.setPageSize(2);
        req.setFromDate(DAY.minusDays(2).toString());
        req.setToDate(DAY.toString());
        return req;
    }

    private void assertTraversal(String... expected) {
        assertTraversal(request(), expected);
    }

    private void assertTraversal(TransactionInquiryRequest req, String... expected) {
        var seen = new HashSet<String>();
        var labels = List.of(expected);
        for (int start = 0; start < labels.size(); start += req.getPageSize()) {
            var page = service.inquireTransactions(req).getPagination();
            int end = Math.min(start + req.getPageSize(), labels.size());
            assertEquals(labels.subList(start, end), page.getTransactions().stream().map(TransactionItem::getTxnRef1).toList());
            assertEquals(end < labels.size(), page.getHasMoreData());
            if (end < labels.size()) {
                assertNotNull(page.getNextCursor());
                assertTrue(page.getNextCursor().matches("[0-9]{9}"));
                assertTrue(seen.add(page.getNextCursor()), "cursor must advance");
                req.setCursor(page.getNextCursor());
            } else {
                assertNull(page.getNextCursor());
            }
        }
    }

    @Test
    void skipsChildWithoutBg3InfoAcrossHistoricalPages() throws Exception {
        children(A, B);
        when(bg.queryAccountInfo(argThat(req -> req.getDfhcommarea().getQaechcc().getBgech7e0()
                .getEh7e0Record().getEh7e0Input().getEh7e0CacI().getEh7e0AccI() == 1L))).thenReturn(null);
        add(A, "120400", 4, 4, "skipped");
        add(B, "120300", 3, 3, "b3");
        add(B, "120200", 2, 2, "b2");
        add(B, "120100", 1, 1, "b1");
        assertTraversal("b3", "b2", "b1");
    }

    @Test
    void allChildrenWithoutBg3InfoReturnAnEmptyTerminalPage() throws Exception {
        children(A, B);
        add(A, "120300", 3, 3, "a3");
        add(B, "120200", 2, 2, "b2");
        add(B, "120100", 1, 1, "b1");
        var req = request();
        String next = service.inquireTransactions(req).getPagination().getNextCursor();
        when(bg.queryAccountInfo(any())).thenReturn(null);
        for (String cursor : List.of("", next)) {
            req.setCursor(cursor);
            var response = service.inquireTransactions(req);
            assertEquals("000", response.getResponseCode());
            var page = response.getPagination();
            assertTrue(page.getTransactions().isEmpty());
            assertFalse(page.getHasMoreData());
            assertNull(page.getNextCursor());
        }
    }

    @Test
    void emptyLastChildDoesNotHideTheEarlierChildsRemainingRow() throws Exception {
        children(A, B);
        add(A, "120300", 3, 3, "a3");
        add(A, "120200", 2, 2, "a2");
        add(A, "120100", 1, 1, "a1");
        assertTraversal("a3", "a2", "a1");
    }

    @Test
    void mergedOverflowSuppliesAUsableCursorEvenWhenEachChildIsExhausted() throws Exception {
        children(A, B);
        add(A, "120300", 3, 2, "a3");
        add(A, "120200", 2, 1, "a2");
        add(B, "120100", 2, 1, "b2");
        assertTraversal("a3", "a2", "b2");
    }

    @Test
    void mapperBindsTheChildOffsetAndLimitAfterOrderingByTransactionTime() throws Exception {
        var config = new Configuration();
        String resource = "mapper/BatchTxnHistoryMapper.xml";
        try (var xml = getClass().getClassLoader().getResourceAsStream(resource)) {
            new XMLMapperBuilder(xml, config, resource, config.getSqlFragments()).parse();
        }
        var query = config.getMappedStatement(BatchTxnHistoryMapper.class.getName() + ".selectChildHistorySlice")
                .getBoundSql(Map.of("currency", "HKD"));
        String sql = query.getSql().replaceAll("\\s+", " ").trim();
        assertTrue(sql.contains("ORDER BY dateStr DESC, LPAD(h.TXN_TIME, 6, '0') DESC NULLS LAST, h.TXN_SEQ_NO"));
        assertTrue(sql.endsWith("OFFSET ? ROWS FETCH NEXT ? ROWS ONLY"));
        assertEquals(List.of("accountId18", "fromDate", "toDate", "currency", "offset", "limit"),
                query.getParameterMappings().stream().map(ParameterMapping::getProperty).toList());
    }

    @Test
    void historicalLimitAndContinuationBothUseTransactionTime() throws Exception {
        children(A);
        add(A, "110000", 3, 3, "eleven");
        add(A, "100000", 2, 2, "ten");
        add(A, "150000", 1, 1, "fifteen");
        assertTraversal("fifteen", "eleven", "ten");
    }

    @Test
    void equalTimesAndReferencesStayStableAcrossFullPagesAndDateChanges() throws Exception {
        children(B, A, A);
        add(B, DAY, "090000", null, 1, "b", "HKD");
        add(A, DAY, "090000", null, 2, "a2", "HKD");
        add(A, DAY, "090000", null, 1, "a1", "HKD");
        for (int seq = 3; seq > 0; seq--) {
            add(A, DAY.minusDays(1), "230000", "000000001", seq, "older" + seq, "HKD");
        }
        add(B, DAY, "235959", "000000002", 1, "another currency", "USD");
        add("000000000000000003", DAY, "235959", "000000002", 1, "another account", "HKD");
        add(A, DAY, null, null, 3, "missing time", "HKD");
        assertTraversal("a1", "a2", "b", "missing time", "older1", "older2", "older3");
    }

    @Test
    void traversesSingleAccountWith17Rows() {
        assertTraversalWithReusedReferences(1, 17);
    }

    @Test
    void traversesTwoChildrenWith178Rows() {
        assertTraversalWithReusedReferences(2, 178);
    }

    @Test
    void traversesThreeChildrenWith153Rows() {
        assertTraversalWithReusedReferences(3, 153);
    }

    @Test
    void traversesFiveChildrenWithEightRows() {
        assertTraversalWithReusedReferences(5, 8);
    }

    @Test
    void traversesTenChildrenWith30Rows() {
        assertTraversalWithReusedReferences(10, 30);
    }

    @Test
    void traversesTwentyChildrenWith60Rows() {
        assertTraversalWithReusedReferences(20, 60);
    }

    private void assertTraversalWithReusedReferences(int childCount, int rows) {
        String[] children = IntStream.rangeClosed(1, childCount)
                .mapToObj(i -> "%018d".formatted(i)).toArray(String[]::new);
        children(children);
        List<String> expected = new ArrayList<>();
        for (int i = rows - 1; i >= 0; i--) {
            String label = "row-" + i;
            add(children[i % children.length], LocalTime.NOON.plusSeconds(i).format(TXN_TIME), i % 7, i, label);
            expected.add(label);
        }
        var req = request();
        if (childCount == 2) req.setAccountType("CUR");
        assertTraversal(req, expected.toArray(String[]::new));

        int pages = (rows + req.getPageSize() - 1) / req.getPageSize();
        verify(history, times(childCount * pages)).selectChildHistorySlice(anyString(), eq("HKD"), eq(req.getFromDate()),
                eq(req.getToDate()), anyLong(), eq(req.getPageSize() + 1));
        verify(history).selectHistoricalReferences(anyList(), eq(req.getFromDate()), eq(req.getToDate()), anyString(), anyString());
        verifyNoMoreInteractions(history);
    }

    @Test
    void replaysCursorAndRejectsAnExpiredOrOutOfScopeCursor() throws Exception {
        children(A, B);
        add(A, "120300", 3, 1, "first");
        add(B, "120200", 2, 1, "second");
        add(A, "120100", 1, 2, "third");
        var req = request();
        req.setCursor(service.inquireTransactions(req).getPagination().getNextCursor());
        for (int retry = 0; retry < 2; retry++) {
            var page = service.inquireTransactions(req).getPagination();
            assertEquals(List.of("third"), page.getTransactions().stream().map(TransactionItem::getTxnRef1).toList());
            assertFalse(page.getHasMoreData());
            assertNull(page.getNextCursor());
        }
        var otherWindow = request();
        otherWindow.setFromDate(DAY.toString());
        otherWindow.setCursor(req.getCursor());
        assertEquals(500066, assertThrows(ParameterException.class, () -> service.inquireTransactions(otherWindow)).getErrCode());
        cache.getCache(CacheConfig.VARIABLE).clear();
        assertEquals(500066, assertThrows(ParameterException.class, () -> service.inquireTransactions(req)).getErrCode());
    }

    @Test
    void newlyIssuedCursorsSkipReservedTransactionReferences() throws Exception {
        children(A);
        add(A, "120400", 4, 4, "four");
        add(A, "120300", 3, 3, "three");
        add(A, "120200", 2, 2, "two");
        var req = request();
        String candidate = service.inquireTransactions(req).getPagination().getNextCursor();
        cache.getCache(CacheConfig.VARIABLE).clear();
        add(A, "120100", Integer.parseInt(candidate), 1, "one");
        when(history.selectHistoricalReferences(eq(List.of(A)), eq(req.getFromDate()), eq(req.getToDate()),
                anyString(), anyString())).thenAnswer(call -> {
            String low = call.getArgument(3);
            String high = call.getArgument(4);
            return candidate.compareTo(low) >= 0 && candidate.compareTo(high) <= 0 ? List.of(candidate) : List.of();
        });
        assertNotEquals(candidate, service.inquireTransactions(req).getPagination().getNextCursor());
        assertTraversal("four", "three", "two", "one");
    }

    @Test
    void crossesAnOccupiedBlockWithoutRecheckingEachCandidate() {
        children(A);
        for (int i = 6; i >= 1; i--) add(A, "120000", i, i, "row-" + i);
        var req = request();
        String first = service.inquireTransactions(req).getPagination().getNextCursor();
        var low = ArgumentCaptor.forClass(String.class);
        var high = ArgumentCaptor.forClass(String.class);
        verify(history).selectHistoricalReferences(eq(List.of(A)), eq(req.getFromDate()), eq(req.getToDate()),
                low.capture(), high.capture());
        int blockStart = Integer.parseInt(low.getValue());
        var reserved = IntStream.range(blockStart, Integer.parseInt(first)).mapToObj(Integer::toString).toList();
        when(history.selectHistoricalReferences(List.of(A), req.getFromDate(), req.getToDate(), low.getValue(), high.getValue()))
                .thenReturn(reserved);
        cache.getCache(CacheConfig.VARIABLE).clear();
        clearInvocations(history);

        assertEquals(first, service.inquireTransactions(req).getPagination().getNextCursor());
        req.setCursor(first);
        String next = service.inquireTransactions(req).getPagination().getNextCursor();
        assertEquals(Integer.toString(blockStart - 2), next);
        assertEquals(next, service.inquireTransactions(req).getPagination().getNextCursor());
        req.setCursor(next);
        assertFalse(service.inquireTransactions(req).getPagination().getHasMoreData());
        req.setCursor(null);
        req.setPageSize(4);
        assertEquals(next, service.inquireTransactions(req).getPagination().getNextCursor());
        verify(history, times(2)).selectHistoricalReferences(anyList(), anyString(), anyString(), anyString(), anyString());
    }

    @Test
    void acceptsAnExistingNineDigitHistoricalReference() throws Exception {
        children(A);
        add(A, "120300", 999999999, 1, "issued before upgrade");
        var second = add(A, "120200", 2, 2, "second");
        var third = add(A, "120100", 1, 3, "third");
        var req = request();
        req.setCursor("999999999");
        when(history.selectHistoricalReferences(List.of(A), req.getFromDate(), req.getToDate(), req.getCursor(), req.getCursor()))
                .thenReturn(List.of(req.getCursor()));
        when(history.selectBatchTxnHistoryByCursor(A, "HKD", req.getFromDate(), req.getToDate(), 999999999L, 2))
                .thenReturn(List.of(second, third));
        var page = service.inquireTransactions(req).getPagination();
        assertEquals(List.of("second", "third"), page.getTransactions().stream().map(TransactionItem::getTxnRef1).toList());
        assertNull(page.getNextCursor());
    }
}
