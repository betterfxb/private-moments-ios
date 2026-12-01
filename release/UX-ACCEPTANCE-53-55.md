# 第 53–55 批原生操作验收

| 批次 | 目标 | 依赖 | 验收标准 |
| --- | --- | --- | --- |
| 53 | 复验 iPad 全屏预检失败后的换机保护，以及两种字号的原生窄窗编辑。 | 第 52 批换机脚本、失败留证和独立模拟器配置。 | 本地行为测试验证有界恢复及业务失败传播。云端用新设备确认实际横竖屏、键盘续写及窄窗拖动。若自然触发恢复，核对两个设备与首轮 XCResult，否则记录该次未触发。归档原图。 |
| 54 | 大字号下从首页历史日期进入补记，再在时间线找回同日记录。 | 第 53 批验收与首页、补记、时间线现有导航。 | 从正常 UI 选历史日期，补记沿用所选日期，保存后能在时间线找回并读回日期、备注和标签。中英两个界面保留可读的日期状态和关键动作，归档原生截图。 |
| 55 | 对终稿做无签名集成回归并更新项目记忆。 | 第 54 批端到端流程验收。 | 相关 iPad/iPhone 原生测试和核心构建通过。核对截图、日志及提交对应关系，把真机和账号依赖登记在项目清单。 |

真机旋转锁、实际拼音候选、外接键盘、VoiceOver 和签名安装沿用[设备与产品待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)。

## 第 53 批 · 复验 iPad 旋转与窄窗编辑

同一基线 `58c1c1c` 的标准和最大辅助字号用例分别通过真实窗口拖动。两次都从 630 点缩到 513 点，再扩大到 768 点，当前字段继续从原插入位置收键，时间线详情回读通过。原图中键盘、光标和字段计数均可辨别。[标准字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46229018228) · [最大辅助字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46229018328) · [513 点标签原图](evidence/batch-53/46229018328/ipad-dark-accessibility/Pad-journal-live-tag-narrow.png)

最大辅助字号旋转基线完成真实横屏预检，跨到横向编辑后只有备注框最上方约 35.5 点可见，并被键盘附件进一步遮住。它停在原有可见性断言，未触发换机。`61f9e56` 在大字号 iPad 备注聚焦时随视口稳定重新定位编辑框，原软件键盘和焦点继续沿用。Windows 的三项换机逻辑测试通过，涵盖四种结果。[同源码失败作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46229017546) · [失败原图](evidence/batch-53-rotation-baseline/46229017546/ipad-dark-accessibility/Pad-journal-live-note-landscape-obscured.png)

修复后最大辅助字号完成 1032 × 1376 → 1376 × 1032 → 1032 × 1376 点的真实往返，横屏备注编辑框完整显示在 `y = 134.5–338.5`，键盘附件计数在 `y = 502.5`。续写后能保存并从时间线读回。独立窗口用例再次完成 630 → 513 → 768 点的拖动和原光标续写。本轮这两项通过作业均未自然进入换机分支。保留第 52 批真实触发的首份日志与 XCResult 对照。[横竖屏](https://github.com/betterfxb/private-moments-ios/actions/runs/46237110000) · [横屏原图](evidence/batch-53/46237110000/ipad-dark-accessibility/Pad-journal-live-note-landscape.png) · [最大字号窄窗](https://github.com/betterfxb/private-moments-ios/actions/runs/46237108952) · [第 52 批自动换机](https://github.com/betterfxb/private-moments-ios/actions/runs/46226730445/artifacts/15297500176)

标准字号复跑首轮检测到键盘出现，但紧接着检查可点按状态时失败。`7fe342e` 的 XCTest 现在等待键盘实际可点按且位置稳定，仍沿用真实系统输入和原有数据断言。复跑完成了真实横竖屏往返、输入和保存回读。[首轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46237108486) · [通过作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46238046522)

云端 Linux 计划作业也执行并通过全部 3 项换机逻辑测试及其余范围测试，共 39 项。以确定性夹具验证成功和业务失败直接退出、仅指定预检失败时换机一次、保存首轮现场、以及第二次失败向上传递。[云端计划作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46237110000/job/141265476815)

## 第 54 批 · 首页选日、补记和时间线找回

选日后首页定位到当天的记录区，把日期、记录数和「补记这一天」放在一起。选中未来日期时记录区仅用于浏览。日历加入「昨天」快捷项并继续支持原生月历中的其他日期。空日用「已记录 0 次」和就地操作传达状态。大字号补记把发生日期作为可访问值提供，时间线仍使用现有搜索。测试先放入当天对照记录，再补记昨天，用标签缩小到一条结果，在详情核对选中日期和备注。[原生滚动接口](https://developer.apple.com/documentation/swiftui/scrollviewproxy/scrollto(_:anchor:))

仅含测试的 `135724c` 在 iPhone SE（第 3 代）最大辅助字号复现了原问题。关闭选日弹窗后仍停在首页封面，所选日期与补记入口无法一起操作。`2813434` 在同型号标准字号走通两种语言的完整路径，并归档选日、补记、键盘、时间线和详情原图。[先行原生失败](https://github.com/betterfxb/private-moments-ios/actions/runs/46238404961) · [基线原图](evidence/batch-54/46238404961/compact-dark-accessibility-home-date-journey/Today-en-History-action-missing.png) · [标准字号作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46238506521) · [中文时间线](evidence/batch-54/46238506521/compact-light-home-date-journey/Today-zh-Hans-History-05-Timeline.png)

`2813434` 的最大辅助字号行为也通过。原图复核发现英文日历标题显示为省略文本，中文备注键盘工具栏叠在页底保存按钮上。`cf1a45e` 为大字号使用短标题和日期显示，保留完整的可访问日期。在 iPhone 大字号备注聚焦时保留顶部保存，收键后恢复页底动作。首页日期区补上与导航栏的间距。新增断言核对键盘打开时顶部保存可用、页底动作退出，以及收键后页底动作恢复。[调整前最大字号作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46239674545) · [原英文日历](evidence/batch-54/46239674545/compact-dark-accessibility-home-date-journey/Today-en-History-01-Choose.png) · [原中文备注键盘](evidence/batch-54/46239674545/compact-dark-accessibility-home-date-journey/Today-zh-Hans-History-04-Note.png)

终稿 `cf1a45e` 在 iPhone SE（第 3 代）标准及最大辅助字号各通过同一条双语原生测试。每种配置核对 14 张原图，涵盖选日、日期区、表单、软件键盘、时间线与详情。最大字号原图确认英文标题可完整阅读、中文补记操作和日期同屏、键盘附件与顶部保存互不遮挡、详情中的多行标签可完整显示。时间线在最大字号下仍受系统搜索栏宽度限制，原图中的长查询只显示前段，测试核对了实际单条匹配和完整详情。[标准字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46241314755) · [最大辅助字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46241309462) · [英文日历](evidence/batch-54/46241309462/compact-dark-accessibility-home-date-journey/Today-en-History-01-Choose.png) · [中文日期区](evidence/batch-54/46241309462/compact-dark-accessibility-home-date-journey/Today-zh-Hans-History-02-Day.png) · [中文备注键盘](evidence/batch-54/46241309462/compact-dark-accessibility-home-date-journey/Today-zh-Hans-History-04-Note.png) · [时间线](evidence/batch-54/46241309462/compact-dark-accessibility-home-date-journey/Today-zh-Hans-History-05-Timeline.png) · [详情标签](evidence/batch-54/46241309462/compact-dark-accessibility-home-date-journey/Today-zh-Hans-History-07-Saved-Tag.png)

## 第 55 批 · 同源码无签名集成

集成沿用上述已拍摄原图的应用源码 `cf1a45e`。测试使用 macOS 托管运行器、真实 iOS／iPadOS 模拟器与独立合成记录库。

| 验收范围 | 结果 | 证据 |
| --- | --- | --- |
| 核心回归与无签名构建 | 73 项应用单测及 8 个原生 UI 用例通过，覆盖新增历史补记链路。Debug 和 Release 均构建成功，Release 排除调试测试钩子。 | [核心作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46253642089) · [XCTest 收据](evidence/batch-55/46253642089/compact-light-core/xctest.json) |
| 小屏最大字号原生图库 | 双语图库通过，复验首页选日、周菜单和时间线搜索。 | [图库作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46253640760) · [中文周菜单原图](evidence/batch-55/46253640760/compact-dark-accessibility-gallery/Week-menu-zh-Hans.png) |
| iPad 最大字号全屏旋转 | 窗口真实经过 1032 × 1376 → 1376 × 1032 → 1032 × 1376 点，备注框完整可见、标签与备注可续写和读回。此次实跑首台完成预检。 | [旋转作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46253643214) · [横屏原图](evidence/batch-55/46253643214/ipad-dark-accessibility/Pad-journal-live-note-landscape.png) |
| iPad 最大字号窄窗 | 窗口从 630 点拖至 513 点，再扩大到 761 点。原光标处继续输入、保存和读回通过。 | [窄窗作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46253644079) · [513 点标签原图](evidence/batch-55/46253644079/ipad-dark-accessibility/Pad-journal-live-tag-narrow.png) |
| iOS 17 兼容 | 实际 iOS 17.5 运行时在 iPhone 15 模拟器通过 6 项单测和 6 个原生 UI 用例。无签名 Release 检查通过，最低部署版本为 iOS 17.0。 | [兼容作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46253643391) · [XCTest 收据](evidence/batch-55/46253643391/ios17/xctest.json) |

Windows 的 66 项工具测试通过。验证脚本 Bash 语法、本地化 311 键、Xcode 工程 113 对象、双语发布材料审计和 Git 空白检查通过。发布材料仍有 Bundle ID、发布者字段及审核备注占位项，真机与签名待办已登记。[设备与产品待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)

归档含 81 张原生 PNG 与 14 份截图收据，记录每张原图的尺寸、SHA-256、受测提交和云端产物号。五份终稿集成 XCTest 收据均指向 `cf1a45e`，保留先行失败、视觉调整前与终稿的独立记录。
