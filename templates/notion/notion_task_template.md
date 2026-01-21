---
tools: [Notion]
title: "{{TASK_NAME}}"
root_env_var: "{{ROOT_ENV_VAR}}" # 用于定位上传物料或外部期望值文件的根目录

description: |
  {{SHORT_DESCRIPTION}}
  
  前置物料:
    - 源页面数: {{SOURCE_PAGE_COUNT}}  # 如: 6
    - 页面类型示例: {{EXAMPLE_PAGE_TYPES}}  # 如: 职能页/项目页/规范页
    - 如果使用外部期望值文件，请在根目录放置 {{EXPECTED_ASSETS_FILE}}

objectives:
  - 将源页面解析为“内容资产数据库”记录，输出主产物：{{PRIMARY_OUTPUT_NAME}}（格式: {{PRIMARY_OUTPUT_FORMAT}}）
  - 将页面与组织架构数据库建立归属/维护人关系
  - 提取并规范化字段: {{REQUIRED_FIELDS}}  # 列表形式

primary_output:
  name: "{{PRIMARY_OUTPUT_NAME}}"
  format: "{{PRIMARY_OUTPUT_FORMAT}}"  # csv/jsonl/parquet
  required_fields: {{REQUIRED_FIELDS}}  # e.g. ["页面名称","资产分类","归属部门","维护人","原始链接"]
  min_rows: {{MIN_ROWS}}
  unique_key: "{{UNIQUE_FIELD}}"  # 如: 页面名称 或 页面ID

expected_values_source: "{{EXPECTED_ASSETS_SOURCE}}" # 可选值: HARDCODED / EXTERNAL_FILE:relative/path.json / PATTERN_BASED

constraints:
  forbid_modifying_existing_pages: true
  only_create_records_in_target_dbs: true

verification_criteria:
  - 所有源页面均在 {{ASSET_DB_NAME}} 中生成对应记录
  - {{REQUIRED_FIELDS}} 中字段完整且非空
  - 主产物行数 >= {{MIN_ROWS}}
  - 字段 {{UNIQUE_FIELD}} 唯一
  - 关键关系校验示例（用于抽样）:
      - 电商平台 3.0 升级 -> 研发中心 (归属/维护)
      - 生产环境灰度发布流程 -> 运维组 (归属/维护)

rationale_hint: |
  验证脚本将对照 verification_criteria 执行量化检查。不要在描述中写出答案或明确的标识符（如完整的页面 URL），除非作为测试物料上传。将可变项（页面名列表、最小行数等）放在模板占位符中，便于自动替换生成具体题目。
---

# 使用说明

- 替换所有 {{...}} 占位符生成具体题目描述。
- 若选择 expected_values_source: EXTERNAL_FILE:...，请在 root_env_var 指定目录下放置该 JSON/CSV 文件。
