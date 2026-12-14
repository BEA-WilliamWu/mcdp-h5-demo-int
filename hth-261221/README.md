# BCO 261221 HTH 合并源码

本目录收录发布基线 `14c70fd0ba276a2f0d8c6b899d04ce71fa29c8d5` 至评审提交 `dce4770fdd39dda467d070081ce062c7c190b120` 的 318 个变更文件，每个文件均取自评审提交。按仓库相对路径放入同一 261221 基线即可还原此次合并。共新增 228 个文件、修改 90 个文件，没有删除项。独立 batch job 由其项目交付。

从本目录运行 `shasum -a 256 -c SHA256SUMS`。Windows Git Bash 可用 `sha256sum -c SHA256SUMS`。校验使用 Git 提交中的原始字节。

## 数据库

- 首装脚本位于 `consulting/db/branch_change_history/hosttohost/hth_onboarding.sql`。起点为已有 BCO 和 Inquiry、尚无新 HTH 业务表。维护窗口停写后先执行首装，以 BCO 应用账号核实授权，再启用配套的 ORM 和应用版本。
- 同一停写窗口的配对回退脚本位于 `consulting/db/branch_change_history/hosttohost/fallback/hth_onboarding_fallback.sql`。恢复流量前验收普通用户查询、资料修改及通知、付款审批和原有余额 Inquiry。
