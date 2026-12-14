# BCO 261221 HTH 合并源码

本目录收录基线 `14c70fd0ba276a2f0d8c6b899d04ce71fa29c8d5` 到评审提交 `43430a9eba12b918b0f8b5208f660d888385ec36` 的全部 328 个变更文件。按仓库相对路径覆盖对应基线，可还原本次合并的源码树。共新增 236 个文件、修改 92 个文件。独立 batch job 由其项目交付。

从本目录运行 `shasum -a 256 -c SHA256SUMS`。Windows Git Bash 可用 `sha256sum -c SHA256SUMS`。校验使用 Git 提交中的原始字节。

## 数据库

本次脚本位于 [261221_BCOHTH](consulting/db/branch_change_history/261221_BCOHTH/)，首装起点为 BCO 和已上线 Inquiry，尚无新 HTH 业务表。

在同一停写维护窗口内，用 **BCO 配置 owner** 的专用会话执行发布文件。客户端须关闭自动提交，执行并读取前置检查的结果，遇到错误即停止并回滚未提交事务。Oracle DDL 自带提交，安装中断时按下方回退流程处理。

1. 在部署会话中绑定七个 `VARCHAR2` 参数。运行账号为 `:HTH_RUNTIME_OWNER`，BM 策略为 `:BM_MAKER_POLICY`、`:BM_APPROVER_POLICY`，Code 加密密钥为 `:HTH_CODE_KEY`，DSP 连接参数为 `:DSP_MGMT_URL`、`:DSP_MGMT_CLIENT_ID`、`:DSP_MGMT_CLIENT_SECRET`。生产值由部署环境安全提供。
2. 用 SQL*Plus 或 SQLcl 运行 [bcohth_hth_onboarding.sql](consulting/db/branch_change_history/261221_BCOHTH/bcohth_hth_onboarding.sql)。7 个编号脚本与入口放在同一层。先进入 `261221_BCOHTH` 发布目录，再从该目录启动 SQL*Plus 或 SQLcl 并运行 `@bcohth_hth_onboarding.sql`，路径含空格时也按此方式执行。只运行总入口一次，它会在同一会话按顺序调用全部阶段。部署客户端应在 SQL 或操作系统错误时立即停止并回滚未提交事务。查看日志最后一个 `RELEASE_STEP` 可定位出错文件，部分安装失败时使用统一回退。主安装成功后运行 `BCOHTH_ONBOARDING_UI_TOGGLES.sql`。确认两个脚本均成功，并用实际 BCO 应用数据库账号检查新表授权后，再启用对应的 ORM 和应用。发布前后核对普通用户查询、资料修改、付款审批与既有 Inquiry。
3. 如需在同一停写窗口撤回，运行 `fallback/bcohth_hth_onboarding_fallback.sql`。统一回退覆盖仅运行主脚本及已运行两份正向脚本的情形，并保留此前已有的开关值。
