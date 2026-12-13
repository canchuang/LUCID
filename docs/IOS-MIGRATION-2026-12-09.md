# iOS 工程迁移记录 · 2026-12-09

用户已同意公开 iOS 代码并迁入现有公开仓库 canchuang/LUCID。

## 来源与目标

- 来源仓库：canchuang/LUCID-IOS（原仓库保持原状）。
- 来源分支：`codex/native-peinilili-update`。
- 来源提交：`fc24c171e4fb7b2568aaf66916cbbc702d476920`。
- iOS 版本：0.9.2（build 28）。原仓库 main 仍为旧版 `34546fb5a5feae07bc44af507106914a00bb839f`，此次选择近期使用的 iOS 开发分支。
- 目标目录：[`apps/ios/`](../apps/ios/README.md)。

## 范围

迁入该分支全部 35 个文件，包含完整 SwiftPM App、NativeValidation、iOS 文档与原工作流快照。复制内容不作代码修改，原目录相对关系保留。新增入口说明与 Git blob SHA 清单，便于逐文件核对。现有产品和小程序文档保留。

这是当前版本源码快照迁移，不是 Git 历史合并。原来的提交历史和其他开发分支仍在原仓库。后端、模型提示词、测试数据集、React 网页与 Netlify/Render 配置不属于本次 iOS 工程迁移。

原 `.github/workflows/` 保存在 `apps/ios/.github/workflows/`，不会自动运行；需从 `apps/ios/` 解释原命令。本次不新增自动运行或声称旧 CI 已通过。

## 核验

- 全部来源路径均来自固定提交的 Git tree，迁入后通过目标 tree 比对 35 个 blob SHA。
- 其中二进制 Playground 缩略图从本地同版快照读取，先核对 Git SHA 与来源完全一致再迁入。
- 文本文件中未发现明显的硬编码模型密钥、GitHub token 或私钥，未迁入设备配置、真实用户记录和环境文件。
- SwiftPM 源文件和原验证工程相对路径保留，应用标识保持 `design.xihe.lucid.nativehome`。
- Apple SDK 编译、iPad 真机运行与原 CI 执行未在本次验证。原 Playground 软键盘问题也不能视为已解决。

迁入后的运行入口见 [apps/ios/README.md](../apps/ios/README.md)。
