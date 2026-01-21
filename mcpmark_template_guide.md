# MCPMark 任务模板与 Verify 脚本快速指南

## 概览
本指南将把 MCPMark 模板与验证脚本编写规范浓缩为便于模型理解与复用的模板化说明。可直接作为模板填写与任务描述的参考并用于生成 Verify 脚本占位文件。

## 总体流程（简短）
- 选取 1–2 个示例任务，跑通流程以熟悉物料与 Verify 脚本格式（请勿提交）。
- 构造并测试一个任务模板，提交至 MCP3.0 模板库。
- 基于模板构造 1–4 道题目，测试合格后提交题目。

## 模板必填项（最小集合）
- 调用工具：声明工具类型（Filesystem / Github / Notion / Postgres / Playwright）。
- 模板介绍：列出所需物料/前置环境、模板目的、Verify 脚本的核心作用。
- 任务概述（YAML/文本）：给出执行指令，使用 `{{占位符}}` 便于生成具体题目。
- Verify 脚本（Python 框架）：支持只替换占位符即可运行，代码包含清晰注释。

## Verify 脚本关键配置（必须理解）
- 根目录：`ROOT_ENV_VAR`（用于定位测试根目录）。
- 主产物（PRIMARY_OUTPUT_*）：`PRIMARY_OUTPUT_NAME`, `PRIMARY_OUTPUT_TYPE`, `PRIMARY_OUTPUT_FORMAT`, `must_be_in_root`。
- 主产物 schema：必需字段（顺序敏感或无序）、可选字段、别名映射、`min_rows`、唯一性规则（`UNIQUE_FIELD_*`、`error_on_duplicate`）。
- 期望值来源：三选一 `HARDCODED` / `EXTERNAL_FILE:PATH` / `PATTERN_BASED`（正则/枚举/非空/唯一性）。
- 副产物（可选）：`SECONDARY_OUTPUT_NAME`, `ANSWER_KEYWORD_*`, `ANSWER_REGEX`, `rationale_hint`。
- 策略约束：`forbid_modifying_existing_files`、`only_create_files` 列表等。

## Verify 脚本应具备的功能
- 支持读取并标准化各类表格（csv/tsv/jsonl/parquet），统一返回 `headers, rows`。
- `normalize_headers(headers, aliases)`：别名映射到规范名。
- `validate_schema(headers, rows, schema)`：列名顺序/存在性、最小行数校验。
- `check_expected_rows(rows, key_field, expected_rows)`：按 key 精确匹配或逐列比对。
- Pattern-based 校验：正则、枚举、非空、唯一性校验。
- 清晰错误输出，便于定位（缺列/缺行/格式不匹配/重复项）。

## 构造具体任务（模板 → 题目）
- 每个模板最多生成 5 道题。
- 替换模板中所有 `{{占位符}}`，生成 `description`（包含 Task name、Objectives、Verification Criteria、Tips）。
- 修改 Verify 脚本中的占位符为具体值，并补充实际校验逻辑。
- 准备并上传物料（filesystem/github 要上传 ZIP，postgres 上传备份，notion 按要求上传页面）。
- 在平台测试通过后提交（模板提交到 MCP3.0 模板库；题目合格后提交）。

## 写作与校验注意事项（速查）
- 不要在 `description` 中写答案或易引导模型作弊的显式值。
- 验证脚本不得执行任务本身或伪造/创建测试数据。
- `filesystem` 任务路径必须使用相对路径并与物料结构一致。
- 验证点要可量化（列名、列数、最小行数、唯一性、正则匹配等）。
- 错误信息应具体：例如 `Missing column: Email` / `Row X col Y mismatch`。
- 不要使用随机数或计数器影响校验结果。

## 示例：简化模板骨架
```yaml
# 调用工具
tools: [FileSystem]

# 模板描述（简化）
description: |
  Please use FileSystem tools to scan the test directory, extract contact info, and
  create contact_info.csv (columns: Name, Email, Phone). Then write a short answer
  to answer.txt explaining Charlie Davis's profession.

# 占位符示例
PRIMARY_OUTPUT_NAME: "contact_info.csv"
PRIMARY_OUTPUT_FORMAT: "csv"
REQUIRED_FIELDS_IN_ORDER: ["Name", "Email", "Phone"]
MIN_ROWS: 2
SECONDARY_OUTPUT_NAME: "answer.txt"
ANSWER_KEYWORD_1: "Charlie"
```

## 示例：Verify 脚本片段（占位符风格，伪代码）
```python
# 获取测试根目录
def get_test_directory():
    root = os.environ.get("ROOT_ENV_VAR")
    if not root:
        raise ValueError("ROOT directory not provided. Set ROOT_ENV_VAR.")
    return Path(root)

# 读取 CSV -> headers, rows
def read_csv(path):
    with open(path, newline='', encoding='utf-8') as f:
        reader = csv.DictReader(f)
        headers = reader.fieldnames
        rows = [r for r in reader]
    return headers, rows

# 验证主产物
headers, rows = read_csv(test_dir / PRIMARY_OUTPUT_NAME)
if len(rows) < (MIN_ROWS - 1):
    print("❌ Not enough rows")
    sys.exit(1)
for col in REQUIRED_FIELDS_IN_ORDER:
    if col not in headers:
        print(f"❌ Missing column: {col}")
        sys.exit(1)
print("✅ Basic checks passed")
```

## 一句可复用的给模型的简短指令（直接发给模型）
> 请使用 FileSystem 工具：在测试根目录下扫描所有文件，抽取所有人的联系方式，生成 `contact_info.csv`（列顺序：Name, Email, Phone），并在根目录生成 `answer.txt` 回答指定问题。禁止修改已有文件，只能创建 `contact_info.csv` 与 `answer.txt`。校验将按列名、最小行数与邮箱/手机号正则进行验证。

## 下一步建议
- 如需，我可以：
  - 生成完整的 Python Verify 脚本模板（可直接替换占位符运行）；或
  - 将本文件导出为项目中的模板文件并提交 PR（如需要提交仓库修改）。

## 附录：图示建议 — 可用于扩展模板以生成更复杂题目
下面为从你提供的图片中提取的实际修改/扩展建议，已转化为可直接加入模板或题目生成器的要点。

1. 提升操作类型的复杂度（Operation Complexity）
    - 模板占位符：`OPERATION_COMPLEXITY`、`OPERATION_STEPS`
    - 示例：
      - 简单：单一操作（创建页面 / 读取一行 / 删除一条记录）
      - 中等：组合操作（查询 -> 更新 -> 追加汇总）
      - 困难：多步依赖操作（先跨表查询再基于结果更新多张表）

2. 提升数据处理规则的复杂度（Processing Rules）
    - 模板占位符：`DATA_RULES`（如字段映射、计算公式、去重策略）
    - 示例规则：常量映射、数学运算/日期计算、字符串拆分/拼接、条件组合判断

3. 提升物料/数据规模（Data Size）
    - 模板占位符：`MIN_ROWS`、`DATA_VOLUME_HINT`
    - 建议：为不同难度设定不同的数据量（简单 ~10 行，中等 30+ 行，复杂 可批量多页）

4. 构造特例 / 边界情况（Edge Cases）
    - 模板占位符：`EDGE_CASES`（列出 0~N 个特殊场景）
    - 示例：空值、重复引用、循环引用、字段格式异常、跨页面缺失引用

5. 提升任务处理的上下文/依赖程度（Context / Dependencies）
    - 模板占位符：`STEP_DEPENDENCIES`、`CROSS_PAGE_OPERATIONS`
    - 示例：要求先按日期分列、再基于新列生成统计表，或需跨页面/跨数据库引用

6. 增加难度方向（调节项清单）
    - 模板占位符：`DIFFICULTY_DIRECTIONS`（例如：增加操作数、复杂规则、更多特例、跨资源）
    - 推荐方法：将 3 个操作扩展为 4–6 个操作；加入复合条件与数值/百分比计算；添加更多边界情形；加入跨表/跨页面查询

7. 任务描述与验证脚本书写注意点（对模板的直接影响）
    - 明确量化的校验点：列名精确匹配、最小行数、字段非空、唯一性规则、正则校验
    - 验证脚本不得创建或伪造测试数据；应只读取并验证提交的物料
    - 在模板里增加 `rationale_hint` 和 `verification_examples` 占位符，帮助写验证脚本时快速生成断言/抽样规则

如何把这些要点放入原模板：
- 在 `模板必填项` 下新增一段 `可选扩展占位符` 列表（包括上文提到的占位符名），并给出每个占位符的示例值范围。
- 在 `构造具体任务（模板 → 题目）` 步骤中，增加一条："可使用 `DIFFICULTY_DIRECTIONS` 与 `EDGE_CASES` 生成多套同源题目以覆盖不同难度与边界情况"。
- 在 `Verify 脚本关键配置` 中，明确要求实现对 `EDGE_CASES` 的抽样校验与对 `STEP_DEPENDENCIES` 的顺序一致性检查。

以上为从图片中提取并结构化后的建议，已按可插入模板的占位符与示例值组织，便于你后续自动替换生成不同难度的题目。
