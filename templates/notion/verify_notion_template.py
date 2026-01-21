#!/usr/bin/env python3
"""
Notion 验证脚本模板（占位符风格）

使用说明:
- 将文件中的 {{...}} 占位符替换为具体值或将 HARDCODED_EXPECTED_ASSETS 赋为具体字典。
- 可选：设置 ROOT_ENV_VAR 指向包含外部期望值文件的目录。

必填占位符示例:
- {{ASSET_DB_NAME}} 资产数据库名
- {{ORG_DB_NAME}} 组织数据库名
- {{PRIMARY_OUTPUT_NAME}} 主产物名称（例如: content_assets.csv）
- {{PRIMARY_OUTPUT_FORMAT}} 格式: csv/jsonl/parquet
- {{REQUIRED_FIELDS}} 列表，例如 ["页面名称","资产分类","归属部门","维护人","原始链接"]
- {{UNIQUE_FIELD}} 用作唯一键的字段名
- expected values 可通过 HARDCODED_EXPECTED_ASSETS 或 EXTERNAL_FILE 指定
"""

import os
import sys
import json
import csv
import requests
from pathlib import Path
from typing import Dict, List, Any, Optional

# ---------- 占位符（请替换或由生成器填充） ----------
ASSET_DB_NAME = "{{ASSET_DB_NAME}}"
ORG_DB_NAME = "{{ORG_DB_NAME}}"
ROOT_ENV_VAR = os.getenv("{{ROOT_ENV_VAR}}", "")
PRIMARY_OUTPUT_NAME = "{{PRIMARY_OUTPUT_NAME}}"
PRIMARY_OUTPUT_FORMAT = "{{PRIMARY_OUTPUT_FORMAT}}"
REQUIRED_FIELDS = {{REQUIRED_FIELDS}}
MIN_ROWS = {{MIN_ROWS}}
UNIQUE_FIELD = "{{UNIQUE_FIELD}}"
EXPECTED_ASSETS_FILE = "{{EXPECTED_ASSETS_FILE}}"  # 相对 ROOT_ENV_VAR 的路径，若使用 EXTERNAL_FILE
# 若选择 HARDCODED，可以直接把字典赋值给下面变量
HARDCODED_EXPECTED_ASSETS: Optional[Dict[str, Dict[str, Any]]] = None

# Notion API 设置（保持与平台一致）
NOTION_API_KEY = os.getenv("EVAL_NOTION_API_KEY")
NOTION_VERSION = "2022-06-28"
API = "https://api.notion.com/v1"
HEADERS = {
    "Authorization": f"Bearer {NOTION_API_KEY}",
    "Notion-Version": NOTION_VERSION,
    "Content-Type": "application/json",
}

# ---------- 工具函数 ----------

def load_expected_assets() -> Dict[str, Dict[str, Any]]:
    """从 HARDCODED 或 外部文件 加载期望值（返回名称->属性 映射）"""
    if HARDCODED_EXPECTED_ASSETS is not None:
        return HARDCODED_EXPECTED_ASSETS
    if EXPECTED_ASSETS_FILE and ROOT_ENV_VAR:
        p = Path(ROOT_ENV_VAR) / EXPECTED_ASSETS_FILE
        if not p.exists():
            print(f"✗ 外部期望值文件未找到: {p}")
            return {}
        if p.suffix.lower() in (".json", ".jsonl"):
            with open(p, "r", encoding="utf-8") as f:
                return json.load(f)
        # 支持 CSV 简单格式：第一列为名称，后续列为 key=value
        if p.suffix.lower() == ".csv":
            out = {}
            with open(p, newline='', encoding='utf-8') as f:
                reader = csv.DictReader(f)
                for r in reader:
                    name = r.get(REQUIRED_FIELDS[0]) or r.get('name')
                    if not name: continue
                    out[name] = {k: v for k, v in r.items()}
            return out
    return {}


def post(path: str, data: Optional[dict] = None) -> dict:
    try:
        r = requests.post(f"{API}{path}", headers=HEADERS, json=data or {}, timeout=30)
        return r.json() if r.ok else {}
    except Exception as e:
        print(f"✗ API 请求失败: {e}")
        return {}


def find_db(name: str) -> Optional[str]:
    res = post("/search", {"query": name, "filter": {"property": "object", "value": "database"}})
    for d in res.get("results", []):
        ts = d.get("title", [])
        if ts and name in ts[0].get("plain_text", ""):
            return d.get("id")
    return None


def query_db(db_id: str) -> List[dict]:
    rows, cursor = [], None
    while True:
        body = {"start_cursor": cursor} if cursor else {}
        res = post(f"/databases/{db_id}/query", body)
        rows.extend(res.get("results", []))
        if not res.get("has_more"):
            break
        cursor = res.get("next_cursor")
    return rows


def prop_val(p: dict):
    if not p: return None
    t = p.get("type")
    if t == "title":
        return p.get("title", [{}])[0].get("plain_text", "") if p.get("title") else ""
    if t == "rich_text":
        return p.get("rich_text", [{}])[0].get("plain_text", "") if p.get("rich_text") else ""
    if t == "select":
        return p.get("select", {}).get("name", "") if p.get("select") else ""
    if t == "relation":
        return [r.get("id") for r in p.get("relation", [])]
    if t == "people":
        return [u.get("name", "") for u in p.get("people", [])]
    return None

# ---------- 验证步骤 ----------

def check_asset_completeness(assets: Dict[str, dict], expected: Dict[str, dict]):
    print("\n  ┌─ [1] 内容资产库完整性验证")
    found = 0
    for name in expected.keys():
        match = next((v for k, v in assets.items() if name in k), None)
        if match:
            found += 1
            print(f"  │  ✓ 已识别: {name}")
        else:
            print(f"  │  ✗ 缺失: {name}")
    total = len(expected)
    ok = found == total
    print(f"  └─ 结果: {found}/{total} {'✓' if ok else '✗'}")
    return ok


def check_fields_complete(assets_rows: List[dict]):
    print("\n  ┌─ [2] 字段完整性与最小行数验证")
    # 转换为扁平字典列表
    csv_rows = []
    for r in assets_rows:
        row = {}
        for field in REQUIRED_FIELDS:
            row[field] = prop_val(r.get('properties', {}).get(field))
        csv_rows.append(row)

    # 最小行数
    if len(csv_rows) < MIN_ROWS:
        print(f"  │  ✗ 主产物行数不足: {len(csv_rows)} < {MIN_ROWS}")
        return False

    # 字段非空
    missing = []
    for i, row in enumerate(csv_rows, start=1):
        for f in REQUIRED_FIELDS:
            if not row.get(f):
                missing.append((i, f))
    if missing:
        for i, f in missing:
            print(f"  │  ✗ 第 {i} 行缺失字段: {f}")
        return False

    # 唯一性
    vals = [r.get(UNIQUE_FIELD) for r in csv_rows]
    dup = [v for v, c in __import__('collections').Counter(vals).items() if c > 1 and v]
    if dup:
        print(f"  │  ✗ 唯一键 {UNIQUE_FIELD} 存在重复: {dup}")
        return False

    print("  │  ✓ 字段完整性与最小行数通过")
    print("  └─ 结果: ✓")
    return True


def check_relations(asset_rows: List[dict], org_units: Dict[str, dict]):
    print("\n  ┌─ [3] 跨库关联与引用验证")
    id_to_org = {v['id']: k for k, v in org_units.items()}
    orphan = 0
    ok_sample = False
    for r in asset_rows:
        name = prop_val(r['properties'].get(REQUIRED_FIELDS[0]))
        rel = prop_val(r['properties'].get('归属部门')) or []
        if not rel:
            orphan += 1
        else:
            names = [id_to_org.get(rid) for rid in rel]
            # 抽样规则示例: 检查是否有电商平台关联到研发中心
            if '电商平台' in (name or '') and any('研发中心' in (n or '') for n in names):
                ok_sample = True
    if orphan:
        print(f"  │  ✗ 孤儿页面数: {orphan}")
    else:
        print("  │  ✓ 无孤儿页面")
    if ok_sample:
        print("  │  ✓ 抽样关联（电商平台->研发中心）通过")
    else:
        print("  │  ✗ 抽样关联未通过（请人工确认样例是否存在）")

    ok = (orphan == 0) and ok_sample
    print(f"  └─ 结果: {'✓' if ok else '✗'}")
    return ok

# ---------- 主程序 ----------

def main():
    print('\n' + '═' * 60)
    print('  Notion 验证脚本（模板）')
    print('═' * 60)

    if not NOTION_API_KEY:
        print('\n  ✗ 错误: 请设置 EVAL_NOTION_API_KEY 环境变量')
        sys.exit(1)

    expected = load_expected_assets()
    if not expected:
        print('  ⚠️ 未提供期望值（HARDCODED_EXPECTED_ASSETS 或 EXPECTED_ASSETS_FILE）。脚本将执行基础校验。')

    asset_db_id = find_db(ASSET_DB_NAME)
    org_db_id = find_db(ORG_DB_NAME)
    if not asset_db_id or not org_db_id:
        print(f"  ✗ 无法定位数据库: 资产库({bool(asset_db_id)}), 组织库({bool(org_db_id)})")
        sys.exit(1)

    asset_rows = query_db(asset_db_id)
    org_rows = query_db(org_db_id)

    assets = {
        prop_val(r['properties'].get(REQUIRED_FIELDS[0])): {
            'id': r['id'],
            'properties': r['properties']
        } for r in asset_rows
    }

    org_units = {prop_val(r['properties'].get('部门/岗位名')): {'id': r['id']} for r in org_rows}

    results = []
    results.append(check_asset_completeness(assets, expected))
    results.append(check_fields_complete(asset_rows))
    results.append(check_relations(asset_rows, org_units))

    print('\n' + '═' * 60)
    passed = sum(1 for r in results if r)
    print(f"  验证通过项: {passed}/{len(results)}")
    print(f"  最终状态: {'PASS ★' if passed == len(results) else 'FAIL ☆'}")
    print('═' * 60 + '\n')

    sys.exit(0 if passed == len(results) else 1)


if __name__ == '__main__':
    main()
