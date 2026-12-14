# 数据库结构说明（SQLite v1）

数据库文件位于应用沙盒 `Documents/MimiAIFitness/mimi_fitness.sqlite`，开启 `WAL` 日志模式与外键约束，通过 `schema_migrations` 进行版本化迁移，确保后续 App 升级与未来 iCloud 同步扩展不丢失任何历史数据。

## 1. `body_composition_records`（小米体脂秤 19 项独立字段表）
每项指标均使用独立 `REAL` / `TEXT` 字段保存，严禁拼接为单段文本：
- 基础指标：`weight_kg`, `body_score`, `bmi`
- 脂肪指标：`body_fat_percent`, `fat_mass_kg`, `visceral_fat_level`, `waist_hip_ratio`
- 肌肉指标：`muscle_mass_kg`, `muscle_percent`, `skeletal_muscle_mass_kg`
- 身体成分：`body_water_kg`, `body_water_percent`, `protein_kg`, `protein_percent`, `bone_mass_kg`, `bone_mass_percent`
- 代谢及其他：`bmr_kcal`, `body_age`, `lean_body_mass_kg`
- 设备建议与来源：`standard_weight_kg`, `weight_control_advice`, `fat_control_advice`, `muscle_control_advice`, `body_type`, `device_name`, `source_id`, `source_name`, `import_method`, `confidence`, `measured_at`, `recorded_at`, `deleted_at`

## 2. `metric_samples`（统一指标时间序列与溯源表）
- 字段：`id`, `metric_type`, `value`, `unit`, `measured_at`, `recorded_at`, `source_id`, `source_name`, `device_name`, `source_record_id`, `import_method`, `confidence`, `is_manual`, `is_verified`, `sync_status`, `deleted_at`, `notes`
- 唯一去重约束：`UNIQUE(source_id, source_record_id, metric_type)`，防止同一来源重复同步导致重复统计。

## 3. `metric_source_preferences`（单项指标独立来源优先级）
- 主键：`(metric_type, source_id)`
- 字段：`priority_order`, `is_enabled`
- 每项指标独立排序，停用来源不删除历史数据。

## 4. `data_sources` & `data_edit_audits`
- `data_sources`：记录各来源连接状态、最近同步时间与平台真实可确认权限状态。
- `data_edit_audits`：记录人工修正数值的变更前/后值与原始来源 ID，保证完整可追溯。

## 5. `kv_documents`（训练、饮食、睡眠、活动、进化照片、目标、AI 洞察）
- 主键：`(collection, doc_id)`，存储 ISO-8601 编码的结构化 JSON 文档，并支持完整 JSON 备份导入导出。
