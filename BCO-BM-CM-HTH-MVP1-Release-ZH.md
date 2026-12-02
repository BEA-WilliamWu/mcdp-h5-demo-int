# HTH MVP1 BCO BM／CM 技术发布说明

## 1. 发布信息

本页对应《15.1 MVP1 Technical Deployment (DRAFT)》中 Batch 1 的步骤 2.1，列出 BCO 需要交付的 SQL 脚本和 `cdc-application` 代码，以及部署后的验证和回退步骤。

| 项目 | 安排 |
|---|---|
| 环境及范围 | 生产环境（PRD）。覆盖 BCO 银行后台（BM）及企业客户门户（CM）的 HTH 客户开通功能。 |
| BCO 技术部署 | 2026 年 12 月 14 日（Batch 1 计划日期）。建议部署当天将 BM、CM 的 HTH 开通入口均设为关闭，待上线前确认。 |
| DSP 依赖及客户启用 | DSP／Logon API 技术部署计划为 2026 年 12 月 28 日（Batch 2）。BCO 对客户开放 HTH 的日期待确认。 |
| 本次发布版本 | `cdc-application` 获批 tag／commit、BM／CM 前端包版本、后端 EAR 和配置版本待填写。 |
| 回退版本 | 当前生产前端包、EAR、配套配置版本及数据库恢复点待填写。 |
| 参考页面 | 《15.1 MVP1 Technical Deployment (DRAFT)》Batch 1；《HTH MVP1 Release - v1.0》的 Deployment Components。 |

## 2. 发布组件

### 2.1 SQL 脚本

两份脚本均位于 `consulting/db/branch_change_history/hosttohost/`。

| 顺序 | 脚本（相对于上述目录） | 用途 |
|---|---|---|
| 1 | `hth_onboarding.sql` | 首次生产安装。前提是生产环境已有 BCO 和 Inquiry，且脚本涉及的 13 张 HTH 业务表均未创建。脚本同时交付表结构和 BCO 业务配置。 |
| 2 | `story/20261111-BCOHTH-1442&1950/HTH_ONBOARDING_UI_TOGGLES.sql` | 在 `DIGX_CZ_FW_CONFIG_ALL_O` 中分别建立 BM 和 CM 的 HTH 页面开关。缺失项初始值为 `N`，已有值会保留。 |

**首装脚本覆盖范围**

| 脚本章节 | 变更内容 |
|---|---|
| 00–02　数据库与 API 目录 | 检查生产基线和权限，在 `HTH_BEA` 下建立 13 张表，覆盖 API 目录与 URI、公司开通及审批申请、UAM Client ID、证书及证书申请、用户资料、账户与 API 权限、API Password Code。初始化 API 目录及 URI 映射。 |
| 03–10　业务资源与权限 | 配置 BM 公司 HTH 管理、CM 证书管理、用户账户及 API 授权、Code 生成、密码首次设置与重设所需的资源、任务和适配器。配置任务认证映射，并绑定获批的 BM Maker／Approver 策略。 |
| 11–17　通知与审计 | 配置公司启用、停用、修改通知，密码设置或重设成功通知，Code 审批通过邮件，以及用户访问权限通知。补充 HTH 审计分类和证书高风险交易项。 |
| 18–19　接入配置与数据库授权 | 补齐 DSP 接入及 Code 加密配置，保留已有 DSP 配置值。向 BCO 运行账号授予所需的 HTH 表权限。 |

### 2.2 `cdc-application` 代码

前端代码位于 `consulting/channel/extensions/`，后端 Java 代码位于 `consulting/middleware/projects/`。

| 功能 | 主要代码位置 | 本次交付 |
|---|---|---|
| BM 公司 HTH 管理 | 前端 `components/host-to-host/` | 查询公司 HTH 配置，启用、停用或修改服务，查看详情并复核提交内容。启用流程通过 DSP 校验公司 Client ID。 |
| CM 证书、账户及 API 权限 | 前端 `components/corporate-host-to-host/`、`components/account-access-management/` | 维护 HTH 证书，将账户关联到用户，配置各账户可用的 API，并在权限摘要和复核页展示结果。 |
| CM 用户及 API Password | 前端 `components/user-management/`、`components/host-to-host/api-password/` | 创建、查看和编辑 HTH 用户，生成 Code 并展示其用途、状态及到期时间。Code 审批生效后，用户可在 Profile 首次设置或重设密码。密码页的 `transport.js` 和 `dsp-encrypt.js` 随同一前端版本交付。 |
| 审批、活动记录与审计 | 门户的审批及审计页面，后端 `module.approval`、`module.access`、`module.common` | 在 My Approval List、Activity Log 和 Audit Log 展示用户渠道。Audit Log 的 Activity 和 High Risk Transaction 下拉选项按当前门户的 HTH 开关过滤。 |
| HTH 业务服务及对外调用 | 后端 `module.hosttohost`、`appx.service.rest`、`extxface.app.impl` | 提供公司管理、证书、用户访问权限和密码 REST 服务。处理 Code 预约与消费、DSP 公钥获取、密码保存及结果状态更新。 |
| ORM 映射 | `consulting/config/orm/eclipselink/` 下的 `cfg/cz-hosttohost.cfg.xml` 和 `mappings/cz/hosttohost/` | 将 HTH 业务实体映射到对应的生产数据库表，随配套运行配置交付。 |

**发布产物**

| 产物 | 内容 |
|---|---|
| BM／CM 前端静态资源包 | 对应门户的页面、JavaScript、样式和多语言资源。 |
| `obdx.cz.app.domain.ear` | HTH 业务模块 `com.ofss.digx.cz.bea.module.hosttohost.jar`、REST 服务及相关 BCO 业务模块。 |
| `obdx.cz.extsystem.domain.ear` | 外部系统适配器，包括 BCO 调用 DSP 的 `com.ofss.digx.cz.bea.extxface.app.impl.jar`。 |
| `obdx.cz.thirdparty.app.domain.ear` | BCO 共享第三方依赖。是否投放此 EAR，按获批版本与生产基线的差异确认。 |
| `config`、`config_cz` | 与 EAR 配套的运行配置。HTH ORM 映射随 `config_cz` 交付。 |

## 3. 部署步骤

1. **核对版本与数据库基线。** 登记本次及回退版本。由 DBA 确认首装条件、运行账号权限、生产配置及数据库恢复点。若目标库已存在部分 HTH 表，先核对差异并确认适用脚本。
2. **执行数据库首装。** 按变更窗口停止相关应用。使用专用部署会话，以 UTF-8 在 SQLcl 或 SQL*Plus 的脚本模式下执行 `hth_onboarding.sql`。核对 13 张表、运行账号授权、Maker／Approver 映射及通知配置。若中途报错，先确认哪些 DDL 已提交，再确定恢复步骤。
3. **配置两个门户开关。** 执行 `HTH_ONBOARDING_UI_TOGGLES.sql`，查询 `DayOneConfig` 下 `OBDX_BU` 对应的 `ENABLE_HTH_BM_ONBOARDING` 和 `ENABLE_HTH_CM_ONBOARDING`。若按建议关闭入口，确认最终值均为 `N`，尤其要检查部署前已存在的配置项。
4. **部署应用并恢复服务。** 部署获批的 EAR 和配套配置，将前端包投放至对应的 BM／CM Web Server。按既有流程刷新缓存、启动服务，核对门户实际加载的版本。

## 4. 验证与通过条件

| 阶段 | 验证内容与通过条件 |
|---|---|
| Batch 1 技术验证 | 确认 WebLogic 应用启动正常、数据源可用、运行账号可访问 HTH 表、ORM 映射成功加载。核对 BM／CM 前端版本及两个开关的实际值。 |
| Batch 1 业务健康检查 | 由 BDD 验证 BM／CM 登录、现有 User Management Maker／Checker 流程及 Audit Log 查询。开关为 `N` 时，对应 HTH 入口和两个审计下拉框中的 HTH 开通选项应隐藏。通过条件为 BM／CM 功能符合预期、无 Critical／High 生产缺陷、无客户影响。 |
| HTH 启用前 | 核对生产 `DSP.SERVICE_URL` 及 internal APIC 订阅。确认 BM 可调用 `POST /client/v1/exists`，CM 可调用 `POST /password/v1/public-key` 和 `POST /password/v1/modification`。 |
| HTH 受控启用 | 使用获准的测试账号验证 BM Client ID 校验、CM 生成及审批 Code、首次设置或重设密码，再通过 HTH Logon API 验证新密码。记录端到端结果后，按批准安排扩大开放范围。 |

## 5. 回退

- **HTH 入口显示异常。** 将受影响门户的开关设为 `N`，刷新相关缓存并复核菜单和审计下拉选项。开关只控制 UI 可见性。
- **需要回退 BCO 版本。** 恢复上一生产版本的 BM／CM 前端包、EAR 和配套配置。Oracle DDL 会隐式提交，由 DBA 根据已执行的变更及恢复点处理数据库。
- **回退验收。** 技术团队核对应用启动、数据库连接及门户版本，BDD 复测登录、用户管理审批和 Audit Log。将结果记录在父页的 Batch 1 回退清单。
