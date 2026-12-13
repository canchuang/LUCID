# LUCID · 界面与输入设计

本次交付五页布局重排、首页入口统一圆角、语音音量动效与开口后连续静音两秒结束（等待最终识别，超时保留已有结果），以及“陪你理理”入口与标题。输入页采用系统 TextEditor、全屏呈现和 safeAreaInset 底栏。

## 配置与升级

沿用 design.xihe.lucid.nativehome 应用标识、lucid.nativehome 存储键、lucid.cloud.endpoint/provider 配置键以及原有钥匙串 service/account。通过同一工程更新，保留应用数据；Playground 新导入的独立副本不保证使用原数据容器。此提交不包含用户口令、模型密钥或设备数据。

## 验证边界

Windows 环境未完成 Apple SDK 编译和真机自动测试。用户反馈：多版 LUCID 及独立 TextField/TextEditor 工程在 Playground 中有光标但无软键盘，备忘录正常；全屏兼容试验仍未解决。不得将本更新标记为键盘修复成功。语音静音阈值及草稿恢复、旋转、大字号需要真机继续验收。当前开发工具仍是 Playground 4.7 / iOS 26 SDK；这不是 iOS 27 SDK 构建声明。

变更范围限于客户端界面与输入逻辑，服务端及部署配置保持不变。
