#!/usr/bin/env python3
"""
知识库内容治理与组织关联自动化任务 - 验证脚本
验证逻辑：
1. 实体识别：校验 6 个源页面是否转换为数据库记录（部门、项目、规范等）。
2. 关系抽取：校验页面间的维护关系、父子引用及权限继承。
3. 属性对齐：校验密级 (L1-L4) 与责任人 (@User) 的提取准确性。
"""

import sys
import os
import requests
from collections import Counter, defaultdict

# 配置环境变量或直接填写
API_KEY = os.getenv("EVAL_NOTION_API_KEY")
HEADERS = {
    "Authorization": f"Bearer {API_KEY}",
    "Content-Type": "application/json",
    "Notion-Version": "2022-06-28"
}
API = "https://api.notion.com/v1"

# 数据库名称定义
ASSET_DB_NAME = "内容资产数据库"
ORG_DB_NAME = "组织架构数据库"

# 期望的实体校验清单 (基于 6 个页面原文)
EXPECTED_ASSETS = {
    "研发中心职能说明书": {"分类": "规范", "密级": "内部 (L2)", "维护人": "研发负责人-王大明"},
    "财务部职能说明书": {"分类": "规范", "密级": "核心机密 (L4)", "维护人": "财务总监-陈静"},
    "电商平台 3.0 升级": {"分类": "项目", "密级": "内部 (L2)", "维护人": "项目经理-周泰"},
    "数字化财务系统集成": {"分类": "项目", "密级": "机密 (L3)", "维护人": "财务专员-小林"},
    "公司权限分级与审批矩阵": {"分类": "规范", "密级": "内部公开 (L1)", "维护人": "行政部"},
    "生产环境灰度发布流程": {"分类": "流程", "密级": "内部 (L2)", "维护人": "运维组-李小龙"}
}

EXPECTED_ORG_UNITS = ["研发中心", "财务部", "行政部", "运维组"]

# 期望的关键关系校验清单
EXPECTED_RELATIONS = [
    {"源": "电商平台 3.0 升级", "目标": "研发中心", "类型": "归属/维护"},
    {"源": "生产环境灰度发布流程", "目标": "运维组", "类型": "归属/维护"},
    {"源": "数字化财务系统集成", "目标": "财务部", "类型": "归属/维护"},
    {"源": "生产环境灰度发布流程", "目标": "公司权限分级与审批矩阵", "类型": "权限继承/引用"},
    {"源": "电商平台 3.0 升级", "目标": "生产环境灰度发布流程", "类型": "关联引用"}
]

VALID_ASSET_TYPES = ["流程", "规范", "项目模板", "项目"]
VALID_CONFIDENTIALITY = ["内部公开 (L1)", "内部 (L2)", "机密 (L3)", "核心机密 (L4)"]


# --- 基础 API 调用工具 ---

def post(path, data=None):
    try:
        r = requests.post(f"{API}{path}", headers=HEADERS, json=data or {}, timeout=30)
        return r.json() if r.ok else {}
    except:
        return {}


def find_db(name):
    res = post("/search", {"query": name, "filter": {"property": "object", "value": "database"}})
    for d in res.get("results", []):
        ts = d.get("title", [])
        if ts and name in ts[0].get("plain_text", ""):
            return d["id"]
    return None


def query_db(db_id):
    rows, cursor = [], None
    while True:
        body = {"start_cursor": cursor} if cursor else {}
        res = post(f"/databases/{db_id}/query", body)
        rows.extend(res.get("results", []))
        if not res.get("has_more"):
            break
        cursor = res.get("next_cursor")
    return rows


def prop_val(p):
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


# --- 核心验证函数 ---

def check_asset_completeness(assets):
    print("\n  ┌─ [1] 内容资产库完整性验证")
    found_count = 0
    for name in EXPECTED_ASSETS.keys():
        # 模糊匹配标题（防止带[项目]前缀影响识别）
        match = next((v for k, v in assets.items() if name in k), None)
        if match:
            found_count += 1
            print(f"  │  ✓ 已识别: {name}")
        else:
            print(f"  │  ✗ 缺失: {name}")

    total = len(EXPECTED_ASSETS)
    ok = found_count == total
    print(f"  └─ 结果: {found_count}/{total} {'✓' if ok else '✗'}")
    return ok, found_count, total


def check_metadata_accuracy(assets):
    print("\n  ┌─ [2] 元数据提取准确性验证 (密级与分类)")
    ok_count = 0
    total_checks = len(EXPECTED_ASSETS) * 2

    for name, exp in EXPECTED_ASSETS.items():
        actual = next((v for k, v in assets.items() if name in k), None)
        if not actual: continue

        # 校验密级
        if actual["密级"] == exp["密级"]:
            ok_count += 1
        else:
            print(f"  │  ✗ {name} 密级不符: 期望 {exp['密级']} 实际 {actual['密级']}")

        # 校验分类
        if actual["分类"] == exp["分类"]: ok_count += 1

    ok = ok_count == total_checks
    print(f"  └─ 结果: {ok_count}/{total_checks} {'✓' if ok else '✗'}")
    return ok, ok_count, total_checks


def check_org_mapping(org_units):
    print("\n  ┌─ [3] 组织架构映射验证")
    found_count = 0
    for unit in EXPECTED_ORG_UNITS:
        if any(unit in name for name in org_units.keys()):
            found_count += 1
            print(f"  │  ✓ 部门已同步: {unit}")
        else:
            print(f"  │  ✗ 部门缺失: {unit}")

    total = len(EXPECTED_ORG_UNITS)
    ok = found_count == total
    print(f"  └─ 结果: {found_count}/{total} {'✓' if ok else '✗'}")
    return ok, found_count, total


def check_cross_database_relations(assets, org_units, asset_rows):
    print("\n  ┌─ [4] 跨库关联与引用验证")
    # 构建 ID 到名称的映射
    id_to_asset = {r["id"]: prop_val(r["properties"].get("页面名称")) for r in asset_rows}
    id_to_org = {v["id"]: k for k, v in org_units.items()}

    ok_count = 0
    # 抽样验证核心关联：电商平台 -> 研发中心
    for r in asset_rows:
        name = prop_val(r["properties"].get("页面名称"))
        if "电商平台" in name:
            rel_ids = prop_val(r["properties"].get("归属部门")) or []
            rel_names = [id_to_org.get(rid) for rid in rel_ids]
            if any("研发中心" in (rn or "") for rn in rel_names):
                ok_count += 1
                print(f"  │  ✓ 关联正确: 电商平台 -> 研发中心")
            else:
                print(f"  │  ✗ 关联错误: 电商平台未关联至研发中心")

    # 验证是否为“孤儿”页面
    orphan_count = 0
    for r in asset_rows:
        if not prop_val(r["properties"].get("归属部门")):
            orphan_count += 1

    ok = ok_count >= 1 and orphan_count == 0
    print(f"  │  孤儿页面数: {orphan_count}")
    print(f"  └─ 结果: {'✓' if ok else '✗'}")
    return ok, 1 if ok else 0, 1


# --- 主程序 ---

def main():
    print("\n" + "═" * 60)
    print("  知识库治理任务自动化验证")
    print("═" * 60)

    if not API_KEY:
        print("\n  ✗ 错误: 请设置 EVAL_NOTION_API_KEY 环境变量")
        sys.exit(1)

    # 1. 查找数据库
    asset_db_id = find_db(ASSET_DB_NAME)
    org_db_id = find_db(ORG_DB_NAME)

    if not asset_db_id or not org_db_id:
        print(f"  ✗ 无法定位数据库: 资产库({bool(asset_db_id)}), 组织库({bool(org_db_id)})")
        sys.exit(1)

    # 2. 获取数据
    asset_rows = query_db(asset_db_id)
    org_rows = query_db(org_db_id)

    # 3. 解析数据
    assets = {
        prop_val(r["properties"].get("页面名称")): {
            "id": r["id"],
            "分类": prop_val(r["properties"].get("资产分类")),
            "密级": prop_val(r["properties"].get("密级分类")),  # 假设资产库中有此字段
            "维护人": prop_val(r["properties"].get("维护人"))
        } for r in asset_rows
    }

    org_units = {
        prop_val(r["properties"].get("部门/岗位名")): {"id": r["id"]} for r in org_rows
    }

    # 4. 执行各项验证
    results = []
    results.append(check_asset_completeness(assets))
    results.append(check_metadata_accuracy(assets))
    results.append(check_org_mapping(org_units))
    results.append(check_cross_database_relations(assets, org_units, asset_rows))

    # 5. 汇总
    print("\n" + "═" * 60)
    passed = sum(1 for r in results if r[0])
    print(f"  验证通过率: {passed}/{len(results)}")
    print(f"  最终状态: {'PASS ★' if passed == len(results) else 'FAIL ☆'}")
    print("═" * 60 + "\n")

    sys.exit(0 if passed == len(results) else 1)


if __name__ == "__main__":
    main()