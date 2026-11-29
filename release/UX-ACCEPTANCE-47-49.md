# 第 47–49 批操作体验计划与验收

## 执行顺序

| 批次 | 目标与范围 | 依赖 | 验收标准 |
| --- | --- | --- | --- |
| 47 | iPad 软件键盘开启时旋转真实界面和拖动窗口。覆盖未提交的标签、已选标签、备注和编辑焦点。 | 第 46 批及原生 Windowed Apps 测试工具。 | 检查应用窗体方向和宽度。变换后不重新点击字段，直接按软件键盘的字符键，核对字符进入原字段。保存后检查标签、备注及原生截图。 |
| 48 | iPad 横屏或缩放后，把被遮住的活动备注框滚回可见区域，沿用原生编辑器和草稿。 | 第 47 批原图和层级能复现横屏备注框被挡。 | 备注框完整位于导航栏与键盘工具之间，保持原插入位置，保存后可读回原文。标准与最大辅助字号都执行。 |
| 49 | 用生产代码相同的版本做 iPad 与 iPhone 集成回归，归档原图和结果，更新项目记忆。 | 第 47、48 批各自通过。 | iPad 键盘连续性、受影响的 iPhone 双语路径和核心无签名回归通过。记录本轮运行链接和剩余设备验收。 |

需要实际设备的中文拼音候选、外接键盘、VoiceOver 和签名安装继续记录在[设备与产品待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)。

## 第 47 批 · 键盘开启时切换方向和尺寸

首轮 `f27a70d` 确认应用全屏从 1032 × 1376 变为 1376 × 1032 点。失败处的辅助功能层级仍标记备注为键盘焦点，软件键盘和备注计数也在。测试查询小写 `x`，实际按钮的可访问名称为 `X`。按键查询改为兼容两种大小写，仍由软件键盘点按验证字符进入原来的插入位置。[首轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46150108845) · [XCTest 收据](evidence/batch-47/46150108845/ipad-dark-accessibility/xctest.json)

该轮横屏层级记录备注框顶端在 `y = 897.5`，软件键盘从 `y = 589` 开始。备注框因此被完全遮住。第 48 批以此场景验证活动备注编辑区回到可见区域。[竖屏原图](evidence/batch-47/46150108845/ipad-dark-accessibility/Pad-journal-live-note-before-rotation.png) · [横屏问题原图](evidence/batch-47/46150108845/ipad-dark-accessibility/Pad-journal-live-note-landscape-no-live-keyboard.png)

第二轮 `dee3055` 已在备注转横屏、标签转竖屏后分别用软件键盘继续输入。标签的窗口从 630 缩到 513 点，系统键盘点按也送到了原字段，但因拖动前重新点开字段时光标停在开头，测试对「总在末尾」的假设失败。现在在拖动前记录实际插入位置，拖动后必须从标记处接着输入，并完整保留原文。[第二轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46151804132) · [窄窗原图](evidence/batch-47/46151804132/ipad-dark-accessibility/Pad-journal-live-tag-narrow-key-did-not-reach-field.png)

第三轮 `21f4714` 的设备方向已报告横屏，应用窗口仍为 1032 × 1376 点，未进入旋转后的输入验证。仅在设备方向已变且窗口未跟随的情况下允许重新发送一次系统旋转事件。验收仍需要窗口实际旋转，操作期间测试不会点回字段。[第三轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46202656989)

`1bb918b` 的首台模拟器在 Xcode 启动应用时超时。新模拟器中，标准和最大辅助字号均完成键盘开启时的两次旋转，以及 630 → 513 → 768 点的窗口拖动，并在原插入位置继续输入。两次都保存并进入了时间线详情，最终断言错把详情中合并显示的多枚标签当成单独的文本控件。末尾按详情实际呈现逐项核对完整标签和备注原文。[启动超时](https://github.com/betterfxb/private-moments-ios/actions/runs/46203672192) · [标准字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46204873342) · [最大辅助字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46204876805)

`ce0cea2` 标准字号通过完整 XCTest，包含保存后读回多行备注和合并标签中的完整自定义标签。并行的最大辅助字号作业再次遇到设备方向与实际窗口不一致。第 48 批保留全套输入断言，并用两个横屏方向验证实际窗口。[完整通过](https://github.com/betterfxb/private-moments-ios/actions/runs/46209943010) · [最大辅助字号未旋转](https://github.com/betterfxb/private-moments-ios/actions/runs/46209942367)

## 第 48 批 · 让编辑中的备注保持可见

两种字号的基线均复现横屏备注遮挡。标准字号下备注框从 `y = 1048.5` 开始，最大辅助字号为 `y = 898.5`，软件键盘从 `y = 589` 开始。窗口重排后使用现有滚动容器定位当前备注框，保留编辑器、草稿和焦点。原生测试直接比较编辑框、导航栏、键盘和工具栏的位置，再从软件键盘继续输入。[标准字号基线](evidence/batch-47/46204873342/ipad-light/Pad-journal-live-note-landscape.png) · [最大辅助字号基线](evidence/batch-47/46204876805/ipad-dark-accessibility/Pad-journal-live-note-landscape.png) · [原生滚动定位](https://developer.apple.com/documentation/swiftui/scrollviewproxy/scrollto(_:anchor:))

`2bc7b0c` 标准字号通过。横屏后的备注框位于 `y = 285.5–381.5`，工具栏计数从 `y = 505` 开始。截图中可看到两行备注、当前光标和保存动作。窗口拖动实际经过 630、513、761 点。最大辅助字号作业的设备报告已横向，应用窗口仍保持竖向，未执行新的遮挡断言。后续先在系统全屏状态旋转，再启用系统窗口模式做拖动，避免把两个系统行为绑定到同一前置设置。[标准字号作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46211961746) · [修正后原图](evidence/batch-48/46211961746/ipad-light/Pad-journal-live-note-landscape.png) · [最大辅助字号旋转失败作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46211961749)

将旋转和窗口模式分开后，标准字号在相同应用源码通过，缩放实测 630 → 513 → 768 点。最大辅助字号再次在实际应用界面旋转之前停止，两个横屏方向都未改变窗口几何。接下来增加键盘开启前的实际往返，以区分系统环境能否旋转该窗口与键盘开启后的表现。两种字号的跨设备回归可以独立验证同一应用源码。[标准字号复验](https://github.com/betterfxb/private-moments-ios/actions/runs/46213237254) · [最大辅助字号结果](https://github.com/betterfxb/private-moments-ios/actions/runs/46213236801)
