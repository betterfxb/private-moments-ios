# 第 56–58 批原生搜索验收

| 顺序 | 目标 | 依赖 | 验收标准 |
| --- | --- | --- | --- |
| 56 | 在最大辅助字号下看清并编辑时间线的长查询。 | 第 55 批小屏搜索原图和现有时间线查询状态。 | 小屏原生先行用例复现缺口。展开输入按可用宽度换行，提交后可读回完整关键词。既有快速搜索、结果计数和原生提交保留。 |
| 57 | 验证英文、简体中文长标签的输入、修改、清除及详情找回。 | 第 56 批的展开输入与结果状态。 | 用隔离记录在原生界面输入英文、粘贴实际中文，在错误查询与有效标签之间编辑切换，验证结果、详情、取消和清除。清除关键词后现有日期与标签筛选仍可保留。 |
| 58 | 复验标准字号搜索、大字号、iPad 以及无签名核心流程，并更新项目记忆。 | 前两批原生操作和截图。 | 核心构建、普通搜索和受影响大字号路径通过。按提交归档原图、测试收据和真机待办。 |

拼音候选、VoiceOver 实际朗读、硬件键盘和签名安装继续在[设备待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)跟踪。

## 第 56 批 · 查询完整显示

第 55 批小屏原图显示，最大辅助字号下系统搜索栏保留退出和清除控件，但剩余宽度只能显示查询前段。时间线在辅助字号提供「完整搜索」入口，使用可换行的输入框与现有查询状态。提交后可以从结果区阅读完整关键词并直接再次编辑。系统快捷搜索继续承担即时筛选，标准字号继续使用原有路径。[原搜索栏截图](evidence/batch-54/46241309462/compact-dark-accessibility-home-date-journey/Today-zh-Hans-History-05-Timeline.png) · [Apple 多行输入规范](https://developer.apple.com/documentation/swiftui/view/linelimit(_:)-4hzfa)

先行用例以实际软键盘输入 47 字符的英文标签。iPhone SE（第 3 代）最大辅助字号只在系统栏显示查询前段，用例按预期停在缺少换行编辑入口的断言。`334d7a2` 的 iPad 原生编辑器在软键盘打开时将同一标签完整排为三行，同时能从结果进入对应详情。[先行作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46258900921) · [小屏基线原图](evidence/batch-56/46258900921/compact-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-baseline.png) · [iPad 作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46259013978) · [iPad 键盘原图](evidence/batch-56/46259013978/ipad-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-editing.png)

首次快捷搜索回归发现，在系统键盘提交后插入回显会把空态说明的末行推到标签栏下。`180b4ef` 将多行回显限定在「完整搜索」提交路径，快捷搜索保留原有空态和结果定位。在快捷搜索过程中仍可通过结果区动作展开编辑当前输入。双语图库和系统搜索复跑的两个原生用例均通过。[反馈作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46259019061) · [受影响的空态原图](evidence/batch-56/46259019061/compact-dark-accessibility/Timeline-submitted-explanation-obscured-en.png) · [复跑作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46261106700)

小屏展开用例在最大辅助字号与软件键盘同时启用时成功把英文标签排为四行。提交后验收完整回显，且唯一匹配可进入预置详情。[小屏作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46260173553) · [小屏键盘原图](evidence/batch-56/46260173553/compact-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-editing.png) · [完整关键词原图](evidence/batch-56/46260173553/compact-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-results.png)

## 第 57 批 · 双语编辑与清除范围

完整编辑器提供系统粘贴与输入清除，当前查询仍以提交为准。结果区可直接清除关键词，保留已有日期、标签等筛选。用例按零结果、改正、找回详情、取消更改、只清关键词以及清除全部筛选走查。英语使用软件键盘，简体中文测试真实汉字经系统粘贴进入输入框。[Apple 系统粘贴控件](https://developer.apple.com/documentation/swiftui/pastebutton)

小屏先行用例在错误词返回零结果后，按预期停在缺少「清除」入口。首个 iPad 复跑已完成英文改正、打开详情和取消，清除关键词后计数从零回到一条，但工具栏聚合按钮未暴露选中属性。下一次复验改为读取日期与标签摘要，并打开各自的原生控件确认保留状态。[小屏先行作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46261482117) · [先行原图](evidence/batch-57/46261482117/compact-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-clearing-unavailable.png) · [iPad 首轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46261583821)

`e71d4d8` 在 iPhone SE（第 3 代）和 iPad Pro 13 英寸（M5）的深色最大辅助字号各通过两个原生用例。每台设备各归档 10 张原图。英文用软件键盘输入 47 字符，简体中文用系统控件粘贴实际汉字。两种语言都验证了取消保留已应用的查询，单独清除关键词后日期与标签仍有效，清除所有条件后回到 3 条记录。[iPhone XCTest](evidence/batch-57/46263556919/compact-dark-accessibility-timeline-long-search/xctest.json) · [iPad XCTest](evidence/batch-57/46263389085/ipad-dark-accessibility-timeline-long-search/xctest.json)

小屏原图为 750 × 1334 像素。屏幕键盘打开时英文查询四行及顶部搜索按钮均完整可见，编辑区下方的粘贴和清除会被键盘占去首屏空间。双语替换用例覆盖重新打开编辑器后点按清除。中文原图显示编辑时四行、结果回显时五行及清除后仍在的日期和标签。[英文键盘](evidence/batch-57/46263556919/compact-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-corrected.png) · [中文编辑](evidence/batch-57/46263556919/compact-dark-accessibility-timeline-long-search/Timeline-zh-Hans-LongSearch-corrected.png) · [中文结果](evidence/batch-57/46263556919/compact-dark-accessibility-timeline-long-search/Timeline-zh-Hans-LongSearch-matched.png) · [清除后](evidence/batch-57/46263556919/compact-dark-accessibility-timeline-long-search/Timeline-zh-Hans-LongSearch-cleared.png)

iPad 全屏竖向原图为 2064 × 2752 像素。英文在软键盘打开时完整显示三行，中文在编辑器内显示三行，匹配结果同时显示完整查询和对应记录，进入详情后读回预置备注。此处验证 iPad 全屏，窄窗下的搜索编辑器未在本批原生回拍。[iPad 英文键盘](evidence/batch-57/46263389085/ipad-dark-accessibility-timeline-long-search/Timeline-en-LongSearch-corrected.png) · [iPad 中文编辑](evidence/batch-57/46263389085/ipad-dark-accessibility-timeline-long-search/Timeline-zh-Hans-LongSearch-corrected.png) · [iPad 中文结果](evidence/batch-57/46263389085/ipad-dark-accessibility-timeline-long-search/Timeline-zh-Hans-LongSearch-matched.png) · [iPad 中文详情](evidence/batch-57/46263389085/ipad-dark-accessibility-timeline-long-search/Timeline-zh-Hans-LongSearch-detail.png)

## 第 58 批 · 无签名集成验收

最终应用源码 `e71d4d8` 在 iPhone SE（第 3 代）标准字号的核心作业通过 73 项单测、8 个原生 UI 用例及无签名 Debug 和 Release 构建。原生结果包括修改或删除记录后刷新搜索命中，以及标准字号的历史补记找回。Release 排除调试测试钩子。[核心作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46265060141) · [XCTest 收据](evidence/batch-58/46265060141/compact-light-core/xctest.json)

同一源码在 iPhone SE（第 3 代）最大辅助字号下通过双语图库与系统快捷搜索两项原生测试。回看中英文截图，确认键盘提交后零结果说明末行、匹配记录和标签栏分开可读。[双语回归作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46265089118) · [XCTest 收据](evidence/batch-58/46265089118/compact-dark-accessibility/xctest.json) · [中文空态](evidence/batch-58/46265089118/compact-dark-accessibility/Timeline-search-submitted-zh-Hans.png) · [英文匹配](evidence/batch-58/46265089118/compact-dark-accessibility/Timeline-search-match-submitted-en.png)

最大辅助字号日期与标签回归通过 17 项单测和 1 个双语原生用例。验证多标签的任一／全部匹配、与日期交集、详情返回和取消保留条件。[作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46265062918) · [XCTest 收据](evidence/batch-58/46265062918/compact-dark-accessibility-timeline-tags/xctest.json)

实际 iOS 17.5 运行时通过 6 项单测和 6 个原生 UI 用例，包括编辑、删除后搜索结果更新及双语日期与标签筛选。无签名 Release 的部署下限仍为 iOS 17.0，测试钩子排除检查通过。[兼容作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46265063014) · [XCTest 收据](evidence/batch-58/46265063014/ios17/xctest.json)

Windows 执行 `python -X utf8 -m unittest discover -s tools`、`node tools/audit-localization.mjs`、`node tools/audit-xcode-project.mjs`、`node tools/audit-release-materials.mjs` 和 `bash -n scripts/verify-mac.sh`。68 项工具测试、314 个资源键和 113 个 Xcode 工程对象检查通过。发布材料审计仍提示正式 Bundle ID、发布人隐私政策和 App Review 信息待定。

本轮归档 62 张原生 PNG，涵盖先行复现、修复过程及终稿复验。每张原图已核对像素尺寸、SHA-256、运行编号与受测提交。已把真实拼音候选、VoiceOver、外接键盘和签名真机测试登记在[设备待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)。本批 iPad 搜索截图来自全屏竖向，窄窗搜索仍缺原生截图。中文输入证据来自系统粘贴。
