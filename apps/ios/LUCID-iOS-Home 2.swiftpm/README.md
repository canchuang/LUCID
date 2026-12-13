# LUCID · SwiftUI 工程

[运行指南](../README.md) · [应用配置](Package.swift) · [源码目录](Sources/AppModule)

## 沿着一条记录读代码

| 环节 | 核心文件 |
| --- | --- |
| 打开应用与恢复草稿 | [LUCIDApp](Sources/AppModule/LUCIDApp.swift) · [HomeView](Sources/AppModule/HomeView.swift) · [ThoughtStore](Sources/AppModule/ThoughtStore.swift) |
| 文字与语音 | [RecordEditor](Sources/AppModule/RecordEditor.swift) · [VoiceController](Sources/AppModule/VoiceController.swift) |
| 选择需要与分类 | [NeedAndDecisionViews](Sources/AppModule/NeedAndDecisionViews.swift) · [ClassificationFeedback](Sources/AppModule/ClassificationFeedback.swift) |
| 联网整理 | [CloudClarificationViews](Sources/AppModule/CloudClarificationViews.swift) · [CloudIntelligence](Sources/AppModule/CloudIntelligence.swift) |
| 小结与回看 | [OrganizedTakeawayViews](Sources/AppModule/OrganizedTakeawayViews.swift) · [ReviewView](Sources/AppModule/ReviewView.swift) |

## 回归检查

用虚构内容新建草稿，重新打开后编辑原文。分别走手动整理和取消联网发送两条路径，检查原文是否保留。选择「晚点再看」，从首页回到同一条记录并补记。切换横竖屏，检查键盘焦点、菜单和详情选中状态。

[验证工程](../NativeValidation) · [版本沿革](https://github.com/canchuang/LUCID/blob/ab05cb4c473ecefd5ebe316062be4b8c1a20bdb0/apps/ios/LUCID-iOS-Home%202.swiftpm/README.md)
