# 第 50–52 批云端稳定性与操作验收

| 批次 | 目标 | 依赖 | 验收标准 |
| --- | --- | --- | --- |
| 50 | 在独立模拟器分别验证全屏旋转与系统窗口拖动。保留原综合诊断入口。 | 第 47–49 批的真实窗口、键盘与详情回读证据。 | 标准和最大辅助字号分别执行两个分项。每项实际发生几何变化，至少通过一次独立复验。用软件键盘直接续写，核对光标、标签、两行备注和详情。启动、旋转、拖动和业务断言分别留证。 |
| 51 | 缩短小屏大字号首页按日期查找当天的路径。进入周菜单就能识别并选择「今天」。 | 第 50 批稳定性验证与第 46 批周菜单原图。 | 英文和简体中文的最大辅助字号菜单首屏显示「今天」，点按即筛选当天。能切换其他日期、读回当前选择和清除筛选。 |
| 52 | 用终稿源码做无签名回归，更新项目记忆。 | 第 50、51 批的通过证据。 | iPad 两个分项、小屏双语操作和核心 Debug／Release 检查通过。归档原图和作业记录，登记真机或账号依赖。 |

真机旋转、实际拼音候选、硬件键盘、VoiceOver 和签名安装沿用[设备清单](DEVICE-AND-RECOVERY-DECISIONS.md)。

## 第 50 批 · 独立运行旋转与窗口编辑

上轮曾记录设备方向读数和实际应用窗口不一致，综合用例也将系统窗口模式切换、旋转和拖动串在同一草稿中。将两个新分项安排在各自独立、无签名的云端模拟器中，输入断言继续依赖实际界面几何和软件键盘点按。[设备方向接口](https://developer.apple.com/documentation/xcuiautomation/xcuidevice/orientation) · [系统窗操作](https://support.apple.com/en-us/125309)

在 GitHub Actions 的 `iOS CI` 选择 `rotation_smoke`，并为 `rotation_start` 指定 `journal-keyboard-rotation` 或 `journal-keyboard-resize`。各自可选择 `ipad-light` 或 `ipad-dark-accessibility`。全屏旋转用例从正常补记入口开始，保持软件键盘点按验证原字段和原光标。窄窗用例先启用 Windowed Apps，使用自己的测试库和草稿，在 513 点额外检查备注框完整位于键盘上方。两个用例各自在时间线详情核对保存值。旧的综合诊断仍可单独执行。

本地接线测试先在两个新增场景上按预期失败，补齐 Bash 和工作流分派后通过。在 `9546e5e` 的首轮四个原生作业中，标准与最大辅助字号都确认全屏窗口实际经过 1032 × 1376 → 1376 × 1032 → 1032 × 1376 点，也在单独作业中确认窗口实际经过 630 → 513 → 768 点。[标准旋转](https://github.com/betterfxb/private-moments-ios/actions/runs/46218230792) · [最大字号旋转](https://github.com/betterfxb/private-moments-ios/actions/runs/46218230460) · [标准缩放](https://github.com/betterfxb/private-moments-ios/actions/runs/46218230464) · [最大字号缩放](https://github.com/betterfxb/private-moments-ios/actions/runs/46218229841)

同一源码第二轮有一台最大字号模拟器在首次录入前未旋转窗口，两种横向设备读数均未改变 1032 × 1376 点窗口。为排除镜像预装模拟器的状态差异，这两个分项改用 `simctl create` 创建同型号、同运行时的新设备，然后配置外观和字号。[未通过作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46219325496) · [系统现场](evidence/batch-50/46219325496/ipad-dark-accessibility/Rotation-system-after-unavailable-journal-rotation-readiness-en.png) · [Apple 命令行工具](https://developer.apple.com/documentation/xcode/xcode-command-line-tool-reference)

`4ebf5a6` 新建设备后四项原生作业均通过。两种字号均再次完成全屏旋转，并在对应窄窗作业分别实测 520 与 513 点，再扩大到 768 点。每个作业从独立设备启动，读取真实软件键盘输入和已保存详情。故障的可观察边界已确认在键盘打开前，镜像预装状态是否为根因仍待确认。[标准旋转](https://github.com/betterfxb/private-moments-ios/actions/runs/46220695852) · [最大字号旋转](https://github.com/betterfxb/private-moments-ios/actions/runs/46220695441) · [标准缩放](https://github.com/betterfxb/private-moments-ios/actions/runs/46220695674) · [最大字号缩放](https://github.com/betterfxb/private-moments-ios/actions/runs/46220765096) · [横屏备注](evidence/batch-50/46220695441/ipad-dark-accessibility/Pad-journal-live-note-landscape.png) · [窄窗标签](evidence/batch-50/46220765096/ipad-dark-accessibility/Pad-journal-live-tag-narrow.png)

## 第 51 批 · 大字号周菜单直接选今天

第 46 批的小屏最大辅助字号原图显示，周菜单首屏只能看到部分日期。当天为周六，用户需要滚动再选择。此次保留原生菜单、字阶和其他日期的时间顺序，把当前日放在首行并用已有的双语「今天」命名。无障碍名称继续提供完整日期和记录数。[原问题截图](evidence/batch-46/46133659866/compact-dark-accessibility/Week-menu-current-unavailable-en.png) · [系统菜单排序](https://developer.apple.com/documentation/swiftui/view/menuorder(_:))

`ae6dee6` 使用原有应用源码。英文最大字号实测在打开菜单后，未直接显示以 `Today` 命名的可点条目，触发了本轮先行断言。[先行原生测试](https://github.com/betterfxb/private-moments-ios/actions/runs/46222052108) · [改动前截图](evidence/batch-51/46222052108/compact-dark-accessibility-gallery/Week-menu-today-missing-en.png)

`e6da961` 在 iPhone SE（第 3 代）的最大辅助字号通过完整双语原生图库。两个语言打开菜单后即看到「今天」居首。用例比较了真实菜单行位置，分别点按今天和另一个日期，读取日期标题，再清除筛选并返回最近记录。原图显示保留了系统菜单样式和原有触控行高。[通过作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46223157091) · [简体中文原图](evidence/batch-51/46223157091/compact-dark-accessibility-gallery/Week-menu-zh-Hans.png) · [英文原图](evidence/batch-51/46223157091/compact-dark-accessibility-gallery/Week-menu-en.png)

## 第 52 批 · 同源码无签名回归

以 `e6da961` 作为应用终稿，使用第 51 批通过的双语图库及新启动的 iPad 验证和核心原生作业。每个用例使用独立的模拟器或合成记录库。

同一应用源码的集成作业再次观测到，新建的最大字号模拟器在键盘开启前也可能保持竖向。对这一场景增加一次恢复。XCTest 只有在预检阶段、设备已报告横向、应用在前台且整块显示与应用窗口都仍为竖向时才记录恢复标记。CI 留存首轮日志与 `.xcresult`，在同型号和运行时的新设备上重跑完整用例一次。焦点、输入、位置和保存断言均直接报告失败。第二次失败保留失败状态。Windows 的 Shell 行为测试覆盖首次通过、业务失败、一次恢复以及第二次失败。[终稿预检异常](https://github.com/betterfxb/private-moments-ios/actions/runs/46225517380)

| 范围 | 结果 | 证据 |
| --- | --- | --- |
| 标准字号全屏旋转 | 通过。1032 × 1376 → 1376 × 1032 → 1032 × 1376 点，键盘直接续写与保存回读通过。 | [作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46226730341) |
| 最大辅助字号全屏旋转 | 首台实际显示未转，自动换机一次。第二台完成真实往返、按键续写和详情回读。首个失败及新设备的完成结果均可追溯。 | [作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46226730445) · [首次失败日志与 XCResult](https://github.com/betterfxb/private-moments-ios/actions/runs/46226730445/artifacts/15297500176) · [恢复后横屏原图](evidence/batch-52/46226730445/ipad-dark-accessibility/Pad-journal-live-note-landscape.png) |
| 两种字号的系统应用窗口缩放 | 通过。窗口从 630 点缩至 513 点，标准扩大到 768 点，最大字号扩大到 761 点。窄窗备注框可见，标签和备注各自从原插入位置连续输入并保存。 | [标准](https://github.com/betterfxb/private-moments-ios/actions/runs/46226730285) · [最大字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46226730354) · [513 点标签原图](evidence/batch-52/46226730354/ipad-dark-accessibility/Pad-journal-live-tag-narrow.png) |
| 小屏 iPhone 同应用源码 | 最大辅助字号通过完整双语 UI 图库。核心通过 73 项单测、7 个原生 UI、无签名 Debug／Release，Release 排除测试钩子。 | [双语图库](https://github.com/betterfxb/private-moments-ios/actions/runs/46223157091) · [核心](https://github.com/betterfxb/private-moments-ios/actions/runs/46225514454) · [核心收据](evidence/batch-52/46225514454/compact-light-core/xctest.json) |

本地 `python -X utf8 -m unittest discover -s tools` 的 64 项工具测试通过，`bash -n` 核对三个验证脚本，`git diff --check` 通过。项目的本地化、Xcode 工程和发布材料审计通过。发布身份与真机相关事项见[待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)。本次原生结果来自 iPadOS／iOS 26.2 模拟器，项目记忆保留第 49 批实际 iOS 17.5 结果。

归档并核对 29 张原生 PNG 的尺寸与 SHA-256、12 份截图收据、10 条证据文件链接和 6 份最终 XCTest 收据。最大辅助字号旋转收据包含首轮失败和第二轮通过。
