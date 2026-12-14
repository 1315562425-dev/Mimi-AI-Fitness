# 测试与 IPA 打包交付报告

## 1. 单元测试覆盖范围（`MimiCoreTests`）
- `test19BodyCompositionFieldsIndependentPersistence`: 验证小米体脂秤 19 项指标全部独立建表存储与部分填写（未填字段保持 `nil`）。
- `testDeduplicationAndPerMetricIndependentSourcePriority`: 验证 `UNIQUE(source_id, source_record_id, metric_type)` 去重、各指标独立优先级排序、主显示值解析及停用来源不删历史数据。
- `testEditAuditAndRecycleBinAndBackupRoundtrip`: 验证修改审计溯源、软删除回收站恢复、完整 JSON 备份还原与 CSV 导出。
- `testXiaomiOCRTextParser19Metrics`: 验证小米体脂秤报告文本 19 项指标解析准确率。
- `testTrainingPlateauAndNutritionSafety`: 验证训练停滞检测与肾脏等健康安全限制护栏。

## 2. GitHub Actions 自动测试与 IPA 打包流程
项目已配置 `.github/workflows/build-ipa.yml`（`macos-15` 运行环境）：
1. 执行 `swift test --parallel` 运行全部 `MimiCoreTests` 单元测试。
2. 安装并运行 `xcodegen generate` 生成 `MimiAIFitness.xcodeproj`（最低兼容 iOS 16.6，arm64）。
3. 执行 `xcodebuild archive` 生成无签名 Release `.xcarchive`。
4. 打包 `Payload/MimiAIFitness.app` 为 `MimiAIFitness-Final.ipa` 并上传为 GitHub Actions Artifact（保留 14 天）。

## 3. 当前环境状态说明
当前开发机为 Windows（无本地 Xcode / `swift` 编译器），因此所有源码、XcodeGen 配置、GitHub Actions 打包流水线及单元测试代码已完整创建并提交至本地 Git；推送到 GitHub 仓库的 `main` 分支后，GitHub Actions 将自动执行 `swift test --parallel` 并产出可安装的 `MimiAIFitness-Final.ipa`。
