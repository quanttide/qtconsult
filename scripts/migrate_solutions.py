"""把 qtconsult 旧 provider 的方案契约迁到 qtcloud-consult 数据面。

用法：
    QTCONSULT_TOKEN=... python scripts/migrate_solutions.py
    python scripts/migrate_solutions.py --old-dir ./old-solutions --new-base http://localhost:8080

流程（对应接入指南「方案数据迁移与旧 API 退役」）：
1. 导出：从旧端点 GET /solutions 拉全量（响应信封 {"solutions": [...]}），
   或读本地导出目录 solution/ 下的 *.json——claims/ 是认领记录，不扫。
2. 发号：逐条 POST /solutions 给新数据面，UUID 由数据面生成，客户端不自造；
   parent 置空，name/title/description/content 原样搬。
3. 映射：落 legacy_name -> new_id 的 JSON 文件留档。
4. 对账：回读新数据面，按 name/title/description/content 逐条对拍，
   并确认每个 legacy_name 在新数据面只对应一条、parent 为空。

重跑幂等：新数据面已有同名且四个字段一致时复用其 id；同名但字段不一致默认报错
并在任何写入之前中止，确认后用 `--overwrite-existing` 按旧数据整体覆盖并保留原 id。
"""

from __future__ import annotations

import argparse
import json
import os
import sys
import urllib.error
import urllib.request
from pathlib import Path
from typing import Any

DEFAULT_OLD_BASE = "https://api.quanttide.com/qtconsult"
DEFAULT_NEW_BASE = "https://api.quanttide.com/qtcloud-consult"
DEFAULT_MAPPING = "solution-id-map.json"
TIMEOUT_SECONDS = 30.0
FIELDS = ("name", "title", "description", "content")
REQUIRED_FIELDS = ("name", "title", "content")


class MigrationError(RuntimeError):
    """迁移过程的可读错误：由入口打印后以非零退出码结束。"""


def request_json(
    method: str,
    url: str,
    *,
    token: str | None = None,
    payload: Any | None = None,
) -> Any:
    headers = {"Accept": "application/json"}
    data = None
    if token:
        headers["Authorization"] = f"Bearer {token}"
    if payload is not None:
        headers["Content-Type"] = "application/json"
        data = json.dumps(payload, ensure_ascii=False).encode("utf-8")
    request = urllib.request.Request(url, data=data, headers=headers, method=method)
    try:
        with urllib.request.urlopen(request, timeout=TIMEOUT_SECONDS) as response:
            raw = response.read().decode("utf-8")
    except urllib.error.HTTPError as err:
        body = err.read().decode("utf-8", errors="replace")
        raise MigrationError(f"{method} {url} 失败：HTTP {err.code}：{body}") from err
    except urllib.error.URLError as err:
        raise MigrationError(f"连不上 {url}：{err.reason}") from err
    try:
        return json.loads(raw)
    except json.JSONDecodeError as err:
        raise MigrationError(f"{method} {url} 返回的不是合法 JSON：{err}") from err


def read_old_solutions(
    old_base: str,
    old_file: Path | None,
    old_dir: Path | None,
) -> list[dict[str, str]]:
    if old_file is not None:
        raw = load_json_file(old_file)
        items = unwrap_old(raw, str(old_file))
    elif old_dir is not None:
        if not old_dir.is_dir():
            raise MigrationError(f"旧方案目录不存在：{old_dir}")
        items = []
        for path in sorted(old_dir.glob("*.json")):
            if not path.is_file():
                continue
            raw = load_json_file(path)
            if isinstance(raw, dict) and "solution" in raw:
                raw = raw["solution"]
            items.append(raw)
    else:
        base = old_base.rstrip("/")
        response = request_json("GET", f"{base}/solutions")
        items = unwrap_old(response, f"{base}/solutions")
    return normalize_solutions(items, str(old_file or old_dir or old_base))


def unwrap_old(raw: Any, origin: str) -> list[Any]:
    if isinstance(raw, list):
        return raw
    if isinstance(raw, dict) and isinstance(raw.get("solutions"), list):
        return raw["solutions"]
    raise MigrationError(f"{origin} 不是旧方案清单（要 {{\"solutions\": [...]}} 或数组）")


def load_json_file(path: Path) -> Any:
    try:
        return json.loads(path.read_text(encoding="utf-8"))
    except OSError as err:
        raise MigrationError(f"读不了 {path}：{err}") from err
    except json.JSONDecodeError as err:
        raise MigrationError(f"{path} 不是合法 JSON：{err}") from err


def normalize_solutions(items: list[Any], origin: str) -> list[dict[str, str]]:
    solutions: list[dict[str, str]] = []
    seen: set[str] = set()
    for index, item in enumerate(items):
        if not isinstance(item, dict):
            raise MigrationError(f"{origin} 第 {index + 1} 条不是对象")
        solution: dict[str, str] = {}
        for field in FIELDS:
            value = item.get(field, "")
            if value is None:
                value = ""
            if not isinstance(value, str):
                raise MigrationError(f"{origin} 第 {index + 1} 条的 {field} 不是字符串")
            solution[field] = value
        for field in REQUIRED_FIELDS:
            if not solution[field]:
                raise MigrationError(f"{origin} 第 {index + 1} 条缺 {field}")
        name = solution["name"]
        if name in seen:
            raise MigrationError(f"{origin} 里方案名重复：{name}")
        seen.add(name)
        solutions.append(solution)
    return solutions


def read_new_solutions(new_base: str, token: str | None = None) -> list[dict[str, Any]]:
    base = new_base.rstrip("/")
    response = request_json("GET", f"{base}/solutions", token=token)
    if not isinstance(response, list):
        raise MigrationError(f"{base}/solutions 没返回数组")
    return response


def fields_equal(new: dict[str, Any], old: dict[str, str]) -> bool:
    return all(new.get(field, "") == old[field] for field in FIELDS)


def plan_migration(
    old: list[dict[str, str]],
    current: list[dict[str, Any]],
    overwrite_existing: bool = False,
) -> list[tuple[str, dict[str, str], str | None]]:
    by_name: dict[str, list[dict[str, Any]]] = {}
    for solution in current:
        name = solution.get("name")
        if isinstance(name, str):
            by_name.setdefault(name, []).append(solution)

    plan: list[tuple[str, dict[str, str], str | None]] = []
    errors: list[str] = []
    for solution in old:
        name = solution["name"]
        existing = by_name.get(name, [])
        if not existing:
            plan.append(("create", solution, None))
            continue
        if len(existing) > 1:
            errors.append(f"新数据面已有多条同名方案：{name}（{len(existing)} 条）")
            continue
        solution_id = existing[0].get("id")
        if not isinstance(solution_id, str) or not solution_id:
            errors.append(f"新数据面已有同名方案但缺 id：{name}")
            continue
        if not fields_equal(existing[0], solution):
            if overwrite_existing:
                plan.append(("overwrite", solution, solution_id))
                continue
            errors.append(
                f"新数据面已有同名方案但字段不一致：{name}（id={solution_id}）"
            )
            continue
        plan.append(("reuse", solution, solution_id))
    if errors:
        raise MigrationError("；".join(errors))
    return plan


def write_mapping(path: Path, mapping: dict[str, str]) -> None:
    path.parent.mkdir(parents=True, exist_ok=True)
    tmp = path.with_name(path.name + ".tmp")
    text = json.dumps(mapping, ensure_ascii=False, indent=2, sort_keys=True) + "\n"
    tmp.write_text(text, encoding="utf-8")
    os.replace(tmp, path)


def reconcile(
    old: list[dict[str, str]],
    current: list[dict[str, Any]],
    mapping: dict[str, str],
) -> None:
    by_id = {solution.get("id"): solution for solution in current}
    by_name: dict[str, list[dict[str, Any]]] = {}
    for solution in current:
        name = solution.get("name")
        if isinstance(name, str):
            by_name.setdefault(name, []).append(solution)

    errors: list[str] = []
    for solution in old:
        name = solution["name"]
        solution_id = mapping.get(name)
        if not solution_id:
            errors.append(f"映射缺 {name}")
            continue
        matched = by_id.get(solution_id)
        if matched is None:
            errors.append(f"新数据面找不到 {name} 对应的 id {solution_id}")
            continue
        if not fields_equal(matched, solution):
            errors.append(f"字段对不上：{name}（{solution_id}）")
        if matched.get("parent"):
            errors.append(f"迁移后的 parent 不为空：{name}（{solution_id}）")
        same_name = by_name.get(name, [])
        if len(same_name) != 1:
            errors.append(f"新数据面 name 不唯一：{name}（{len(same_name)} 条）")
    if errors:
        raise MigrationError("对账失败：" + "；".join(errors))


def migrate(
    old_solutions: list[dict[str, str]],
    new_base: str,
    token: str,
    mapping_path: Path,
    *,
    dry_run: bool = False,
    overwrite_existing: bool = False,
) -> dict[str, int]:
    current = read_new_solutions(new_base)
    plan = plan_migration(old_solutions, current, overwrite_existing)

    created = 0
    reused = 0
    overwritten = 0
    mapping: dict[str, str] = {}
    base = new_base.rstrip("/")

    if dry_run:
        for action, solution, solution_id in plan:
            if action == "reuse":
                reused += 1
                print(f"[复用] {solution['name']} → {solution_id}")
            elif action == "overwrite":
                overwritten += 1
                print(f"[覆盖] {solution['name']} → {solution_id}")
            else:
                created += 1
                print(f"[新建] {solution['name']}")
        return {
            "exported": len(old_solutions),
            "created": created,
            "reused": reused,
            "overwritten": overwritten,
        }

    for action, solution, solution_id in plan:
        if action == "reuse":
            reused += 1
            assert solution_id is not None
            mapping[solution["name"]] = solution_id
            print(f"[复用] {solution['name']} → {solution_id}")
            continue
        payload = {field: solution[field] for field in FIELDS}
        if action == "overwrite":
            assert solution_id is not None
            response = request_json(
                "PUT",
                f"{base}/solutions/{solution_id}",
                token=token,
                payload=payload,
            )
        else:
            response = request_json("POST", f"{base}/solutions", token=token, payload=payload)
        if not isinstance(response, dict):
            raise MigrationError(f"写入 {solution['name']} 后返回的不是对象")
        new_id = response.get("id")
        if not isinstance(new_id, str) or not new_id:
            raise MigrationError(f"写入 {solution['name']} 后没有返回 id")
        if response.get("name") != solution["name"]:
            raise MigrationError(
                f"写入 {solution['name']} 后返回的 name 不一致：{response.get('name')}"
            )
        if action == "overwrite" and new_id != solution_id:
            raise MigrationError(
                f"覆盖 {solution['name']} 后 id 变了：{solution_id} → {new_id}"
            )
        mapping[solution["name"]] = new_id
        write_mapping(mapping_path, mapping)
        if action == "overwrite":
            overwritten += 1
            print(f"[覆盖] {solution['name']} → {new_id}")
        else:
            created += 1
            print(f"[新建] {solution['name']} → {new_id}")

    write_mapping(mapping_path, mapping)
    fresh = read_new_solutions(new_base)
    reconcile(old_solutions, fresh, mapping)
    return {
        "exported": len(old_solutions),
        "created": created,
        "reused": reused,
        "overwritten": overwritten,
    }


def parse_args(argv: list[str]) -> argparse.Namespace:
    parser = argparse.ArgumentParser(description="把旧 provider 的方案迁到 qtcloud-consult 数据面")
    parser.add_argument("--old-base", default=DEFAULT_OLD_BASE, help="旧 provider 基址")
    source = parser.add_mutually_exclusive_group()
    source.add_argument("--old-file", type=Path, help="本地导出的方案清单 JSON（信封或数组）")
    source.add_argument(
        "--old-dir",
        type=Path,
        help="本地导出的方案目录（旧桶 solution/ 下的 *.json，claims/ 自动排除）",
    )
    parser.add_argument("--new-base", default=DEFAULT_NEW_BASE, help="新数据面基址")
    parser.add_argument("--token", default=os.environ.get("QTCONSULT_TOKEN"), help="写令牌")
    parser.add_argument("--mapping", type=Path, default=Path(DEFAULT_MAPPING), help="映射文件路径")
    parser.add_argument("--dry-run", action="store_true", help="只读核对与列出计划，不写入")
    parser.add_argument(
        "--overwrite-existing",
        action="store_true",
        help="新数据面已有同名但字段不一致时用旧数据覆盖（保持原 id）",
    )
    return parser.parse_args(argv)


def main(argv: list[str] | None = None) -> int:
    args = parse_args(sys.argv[1:] if argv is None else argv)
    try:
        old_solutions = read_old_solutions(args.old_base, args.old_file, args.old_dir)
        if not args.dry_run and not args.token:
            raise MigrationError("缺写令牌：设 QTCONSULT_TOKEN 或传 --token")
        stats = migrate(
            old_solutions,
            args.new_base,
            args.token or "",
            args.mapping,
            dry_run=args.dry_run,
            overwrite_existing=args.overwrite_existing,
        )
    except MigrationError as err:
        print(f"错误：{err}", file=sys.stderr)
        return 1
    print(
        f"完成：导出 {stats['exported']} 条，新建 {stats['created']} 条，"
        f"复用 {stats['reused']} 条，覆盖 {stats['overwritten']} 条"
        + ("（dry-run，未写入）" if args.dry_run else f"；映射见 {args.mapping}")
    )
    return 0


if __name__ == "__main__":
    raise SystemExit(main())
