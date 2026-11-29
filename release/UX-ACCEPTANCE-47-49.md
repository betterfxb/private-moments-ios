# 第 47–49 批操作体验计划与验收

## 执行顺序

| 批次 | 目标与范围 | 依赖 | 验收标准 |
| --- | --- | --- | --- |
| 47 | iPad 软件键盘开启时旋转真实界面和拖动窗口。覆盖未提交的标签、已选标签、备注和编辑焦点。 | 第 46 批及原生 Windowed Apps 测试工具。 | 检查应用窗体方向和宽度。变换后不重新点击字段，直接按软件键盘的字符键，核对字符进入原字段。保存后检查标签、备注及原生截图。 |
| 48 | 按第 47 批的截图和实测，解决原生编辑流程中仍可复现的操作阻碍。优先处理活动字段或可达操作，复用编辑组件和草稿。 | 第 47 批定位出可重复的状态及验收步骤。 | 原失败或不便的路径通过，键盘开启时可看清活动字段和相关操作，常规字号与最大辅助字号没有回退。 |
| 49 | 用生产代码相同的版本做 iPad 与 iPhone 集成回归，归档原图和结果，更新项目记忆。 | 第 47、48 批各自通过。 | iPad 键盘连续性、受影响的 iPhone 双语路径和核心无签名回归通过。记录本轮运行链接和剩余设备验收。 |

需要实际设备的中文拼音候选、外接键盘、VoiceOver 和签名安装继续记录在[设备与产品待确认清单](DEVICE-AND-RECOVERY-DECISIONS.md)。

## 第 47 批 · 键盘开启时切换方向和尺寸

首轮 `f27a70d` 确认应用全屏从 1032 × 1376 变为 1376 × 1032 点。失败处的辅助功能层级仍标记备注为键盘焦点，软件键盘和备注计数也在。测试查询小写 `x`，实际按钮的可访问名称为 `X`。按键查询改为兼容两种大小写，仍由软件键盘点按验证字符进入原来的插入位置。[首轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46150108845) · [XCTest 收据](evidence/batch-47/46150108845/ipad-dark-accessibility/xctest.json)

该轮横屏层级记录备注框顶端在 `y = 897.5`，软件键盘从 `y = 589` 开始。备注框因此被完全遮住。第 48 批以此场景验证活动备注编辑区回到可见区域。[竖屏原图](evidence/batch-47/46150108845/ipad-dark-accessibility/Pad-journal-live-note-before-rotation.png) · [横屏问题原图](evidence/batch-47/46150108845/ipad-dark-accessibility/Pad-journal-live-note-landscape-no-live-keyboard.png)

第二轮 `dee3055` 已在备注转横屏、标签转竖屏后分别用软件键盘继续输入。标签的窗口从 630 缩到 513 点，系统键盘点按也送到了原字段，但因拖动前重新点开字段时光标停在开头，测试对「总在末尾」的假设失败。现在在拖动前记录实际插入位置，拖动后必须从标记处接着输入，并完整保留原文。[第二轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46151804132) · [窄窗原图](evidence/batch-47/46151804132/ipad-dark-accessibility/Pad-journal-live-tag-narrow-key-did-not-reach-field.png)

第三轮 `21f4714` 的设备方向已报告横屏，应用窗口仍为 1032 × 1376 点，未进入旋转后的输入验证。仅在设备方向已变且窗口未跟随的情况下允许重新发送一次系统旋转事件。验收仍需要窗口实际旋转，操作期间测试不会点回字段。[第三轮作业](https://github.com/betterfxb/private-moments-ios/actions/runs/46202656989)

`1bb918b` 的首台模拟器在 Xcode 启动应用时超时。新模拟器中，标准和最大辅助字号均完成键盘开启时的两次旋转，以及 630 → 513 → 768 点的窗口拖动，并在原插入位置继续输入。两次都保存并进入了时间线详情，最终断言错把详情中合并显示的多枚标签当成单独的文本控件。末尾按详情实际呈现逐项核对完整标签和备注原文。[启动超时](https://github.com/betterfxb/private-moments-ios/actions/runs/46203672192) · [标准字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46204873342) · [最大辅助字号](https://github.com/betterfxb/private-moments-ios/actions/runs/46204876805)
