# 咪咪 AI 健身管理系统 (MimiAIFitness)

iOS 16.6+ 原生 Swift + SwiftUI 私人 AI 健身教练与个人身体数据管理系统。

## 核心模块
1. **首页仪表盘**：身体 8 项核心指标、今日活动/饮食/睡眠/训练总览、DeepSeek AI 与离线智能提醒、三大快捷入口（测量身体 / 记录饮食 / 开始训练）。
2. **身体成分中心**：完整独立存储小米体脂秤 19 项指标，支持 Apple Vision OCR 截图识别确认、手动部分录入、日/周/月/季度/年度 Swift Charts 趋势图。
3. **Apple 健康式数据来源与权限中心**：支持 Apple Health、Apple Watch、iPhone、小米体脂秤、手动录入、图片 OCR、其他设备/App；每项指标独立优先级拖动排序、多来源对比、去重与修改审计。
4. **训练与动作教学库**：增肌减脂 / AB / 上下肢 / 全身 / 自定义计划、9 大肌群动作库、自动带入上次成绩、PR 与停滞检测。
5. **饮食、睡眠、进化档案与 DeepSeek AI 教练**：本地安全存储（Keychain 保存 API Key、私有目录保存进化照片）、透明数据预览、健康安全限制护栏与 JSON/CSV 完整备份恢复。

## 目录结构
- `ios/MimiAIFitness/Sources/Core/`：核心领域模型（19 项身体指标、数据来源、训练/饮食/睡眠/档案/目标）
- `ios/MimiAIFitness/Sources/Database/`：原生 SQLite3 数据库与版本化迁移、备份/恢复仓库
- `ios/MimiAIFitness/Sources/Services/`：数据优先级引擎、HealthKit、Vision OCR、动作库、营养、Keychain、通知、DeepSeek AI
- `ios/MimiAIFitness/Sources/UI/`：五栏原生 SwiftUI 界面
- `ios/MimiAIFitness/Tests/MimiCoreTests/`：核心单元测试
- `.github/workflows/build-ipa.yml`：macOS CI 自动测试与 IPA 打包流水线
