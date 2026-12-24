package com.hkbea.hth.mapper;

import com.baomidou.mybatisplus.core.metadata.IPage;
import com.baomidou.mybatisplus.extension.plugins.pagination.Page;
import com.hkbea.hth.model.TransactionItem;
import org.apache.ibatis.annotations.Mapper;
import org.apache.ibatis.annotations.Param;

import java.math.BigDecimal;
import java.util.List;

@Mapper
public interface BatchTxnHistoryMapper {

    IPage<TransactionItem> selectBatchTxnHistoryByPage(
            Page<TransactionItem> page,
            @Param("accountId18") String accountId18,
            @Param("currency") String currency,
            @Param("fromDate") String fromDate,
            @Param("toDate") String toDate,
            @Param("category") String category,
            @Param("minAmount") BigDecimal minAmount,
            @Param("maxAmount") BigDecimal maxAmount,
            @Param("description") String description,
            @Param("chequeNumber") String chequeNumber);

    List<TransactionItem> selectBatchTxnHistoryByCursor(
            @Param("accountId18") String accountId18,
            @Param("currency") String currency,
            @Param("fromDate") String fromDate,
            @Param("toDate") String toDate,
            @Param("lastAlnovaRefNo") Long lastAlnovaRefNo,
            @Param("pageSize") int pageSize);

    List<TransactionItem> selectChildHistorySlice(
            @Param("accountId18") String accountId18, @Param("currency") String currency,
            @Param("fromDate") String fromDate, @Param("toDate") String toDate,
            @Param("offset") long offset, @Param("limit") int limit);

    List<String> selectHistoricalReferences(@Param("accounts") List<String> accounts, @Param("fromDate") String fromDate,
                                            @Param("toDate") String toDate, @Param("low") String low, @Param("high") String high);

    List<TransactionItem> selectTxnHistoryByCursor(
            @Param("accountId18") String accountId18,
            @Param("fromDate") String fromDate,
            @Param("toDate") String toDate,
            @Param("lastAlnovaRefNo") Long lastAlnovaRefNo);
}
