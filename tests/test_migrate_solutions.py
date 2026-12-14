"""scripts/migrate_solutions.py 的契约测试：用本地假 provider 跑导出、发号、映射与对账。"""

from __future__ import annotations

import json
import os
import subprocess
import sys
import tempfile
import threading
import unittest
import uuid
from http.server import BaseHTTPRequestHandler, ThreadingHTTPServer
from pathlib import Path
from urllib.parse import urlparse

SCRIPT = Path(__file__).resolve().parents[1] / "scripts" / "migrate_solutions.py"
FIELDS = ("name", "title", "description", "content")
TOKEN = "test-token"

OLD_SOLUTIONS = [
    {
        "name": "vibe-coding",
        "title": "AI 编程",
        "description": "摘要一",
        "content": "## 需求\n\n写代码。\n",
    },
    {
        "name": "vibe-working",
        "title": "AI 办公",
        "description": "摘要二",
        "content": "## 需求\n\n改文档。\n",
    },
]


def make_handler(provider):
    class Handler(BaseHTTPRequestHandler):
        def log_message(self, *args):
            pass

        def send_json(self, status: int, payload) -> None:
            raw = json.dumps(payload, ensure_ascii=False).encode("utf-8")
            self.send_response(status)
            self.send_header("Content-Type", "application/json")
            self.send_header("Content-Length", str(len(raw)))
            self.end_headers()
            self.wfile.write(raw)

        def do_GET(self):
            if urlparse(self.path).path != "/solutions":
                self.send_json(404, {"error": {"code": "not_found", "message": "not found"}})
                return
            self.send_json(200, provider.list_payload())

        def do_POST(self):
            if urlparse(self.path).path != "/solutions":
                self.send_json(404, {"error": {"code": "not_found", "message": "not found"}})
                return
            if self.headers.get("Authorization") != f"Bearer {TOKEN}":
                self.send_json(401, {"error": {"code": "unauthorized", "message": "unauthorized"}})
                return
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length).decode("utf-8"))
            provider.posts += 1
            solution = provider.create(body)
            self.send_json(201, solution)

        def do_PUT(self):
            path = urlparse(self.path).path
            if not path.startswith("/solutions/") or urlparse(self.path).query:
                self.send_json(404, {"error": {"code": "not_found", "message": "not found"}})
                return
            if self.headers.get("Authorization") != f"Bearer {TOKEN}":
                self.send_json(401, {"error": {"code": "unauthorized", "message": "unauthorized"}})
                return
            solution_id = path.rsplit("/", 1)[-1]
            length = int(self.headers.get("Content-Length", "0"))
            body = json.loads(self.rfile.read(length).decode("utf-8"))
            provider.posts += 1
            solution = provider.update(solution_id, body)
            if solution is None:
                self.send_json(404, {"error": {"code": "not_found", "message": "not found"}})
                return
            self.send_json(200, solution)

    return Handler


class Provider:
    def __init__(self, mode: str, solutions: list[dict] | None = None):
        self.mode = mode
        self.solutions = [dict(solution) for solution in (solutions or [])]
        self.posts = 0
        self.httpd = ThreadingHTTPServer(("127.0.0.1", 0), make_handler(self))
        self.thread = threading.Thread(target=self.httpd.serve_forever, daemon=True)
        self.thread.start()
        self.base = f"http://127.0.0.1:{self.httpd.server_address[1]}"

    def close(self) -> None:
        self.httpd.shutdown()
        self.httpd.server_close()

    def list_payload(self):
        if self.mode == "old":
            return {"solutions": self.solutions}
        return self.solutions

    def create(self, body: dict) -> dict:
        if not all(body.get(field) for field in ("name", "title", "content")):
            raise AssertionError(f"新数据面收到的字段不全：{body}")
        solution = {"id": str(uuid.uuid4())}
        for field in FIELDS:
            solution[field] = body.get(field, "")
        self.solutions.append(solution)
        return solution

    def update(self, solution_id: str, body: dict) -> dict | None:
        for index, current in enumerate(self.solutions):
            if current.get("id") != solution_id:
                continue
            solution = {"id": solution_id}
            for field in FIELDS:
                solution[field] = body.get(field, "")
            self.solutions[index] = solution
            return solution
        return None


class MigrateSolutionsTest(unittest.TestCase):
    def setUp(self):
        self.tmp = tempfile.TemporaryDirectory()
        self.addCleanup(self.tmp.cleanup)
        self.old = Provider("old", OLD_SOLUTIONS)
        self.addCleanup(self.old.close)
        self.new = Provider("new")
        self.addCleanup(self.new.close)

    def run_script(self, *args: str, token: str | None = TOKEN):
        env = os.environ.copy()
        env.pop("QTCONSULT_TOKEN", None)
        if token is not None:
            env["QTCONSULT_TOKEN"] = token
        return subprocess.run(
            [sys.executable, str(SCRIPT), *args],
            capture_output=True,
            text=True,
            env=env,
            timeout=30,
        )

    def mapping_args(self) -> tuple[Path, list[str]]:
        mapping = Path(self.tmp.name) / "solution-id-map.json"
        return mapping, [
            "--old-base",
            self.old.base,
            "--new-base",
            self.new.base,
            "--mapping",
            str(mapping),
        ]

    def test_migrate_creates_mapping_and_reuses_on_rerun(self):
        mapping, args = self.mapping_args()
        result = self.run_script(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("导出 2 条，新建 2 条", result.stdout)

        ids = json.loads(mapping.read_text(encoding="utf-8"))
        self.assertEqual(set(ids), {"vibe-coding", "vibe-working"})
        self.assertEqual(len(self.new.solutions), 2)
        by_name = {solution["name"]: solution for solution in self.new.solutions}
        for old in OLD_SOLUTIONS:
            migrated = by_name[old["name"]]
            self.assertEqual(migrated["id"], ids[old["name"]])
            for field in FIELDS:
                self.assertEqual(migrated[field], old[field])
            self.assertNotIn("parent", migrated)

        posts = self.new.posts
        result = self.run_script(*args)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("新建 0 条，复用 2 条", result.stdout)
        self.assertEqual(self.new.posts, posts)
        self.assertEqual(json.loads(mapping.read_text(encoding="utf-8")), ids)

    def test_dry_run_does_not_write(self):
        mapping, args = self.mapping_args()
        result = self.run_script(*args, "--dry-run", token=None)
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("dry-run", result.stdout)
        self.assertEqual(self.new.solutions, [])
        self.assertEqual(self.new.posts, 0)
        self.assertFalse(mapping.exists())

    def test_conflict_aborts_before_any_write(self):
        self.new.solutions.append(
            {
                "id": str(uuid.uuid4()),
                "name": "vibe-coding",
                "title": "旧标题",
                "description": "不同摘要",
                "content": "不同正文",
            }
        )
        mapping, args = self.mapping_args()
        result = self.run_script(*args)
        self.assertEqual(result.returncode, 1)
        self.assertIn("字段不一致", result.stderr)
        self.assertEqual(self.new.posts, 0)
        self.assertEqual(len(self.new.solutions), 1)
        self.assertFalse(mapping.exists())

    def test_old_dir_source_skips_claims_directory(self):
        source = Path(self.tmp.name) / "solution"
        claims = source / "claims"
        claims.mkdir(parents=True)
        for solution in OLD_SOLUTIONS:
            (source / f"{solution['name']}.json").write_text(
                json.dumps(solution, ensure_ascii=False), encoding="utf-8"
            )
        (claims / "vibe-coding.json").write_text(
            json.dumps({"solution": "vibe-coding", "org": "e2e"}), encoding="utf-8"
        )
        mapping = Path(self.tmp.name) / "map.json"
        result = self.run_script(
            "--old-dir",
            str(source),
            "--new-base",
            self.new.base,
            "--mapping",
            str(mapping),
        )
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertEqual(
            {solution["name"] for solution in self.new.solutions},
            {"vibe-coding", "vibe-working"},
        )
        self.assertEqual(set(json.loads(mapping.read_text())), {"vibe-coding", "vibe-working"})

    def test_overwrite_existing_replaces_stale_solution(self):
        existing_id = str(uuid.uuid4())
        self.new.solutions.append(
            {
                "id": existing_id,
                "name": "vibe-coding",
                "title": "旧标题",
                "description": "不同摘要",
                "content": "不同正文",
            }
        )
        mapping, args = self.mapping_args()
        result = self.run_script(*args, "--overwrite-existing")
        self.assertEqual(result.returncode, 0, result.stderr)
        self.assertIn("覆盖 1 条", result.stdout)
        self.assertEqual(json.loads(mapping.read_text())["vibe-coding"], existing_id)
        migrated = next(s for s in self.new.solutions if s["name"] == "vibe-coding")
        self.assertEqual(migrated["id"], existing_id)
        old = next(s for s in OLD_SOLUTIONS if s["name"] == "vibe-coding")
        for field in FIELDS:
            self.assertEqual(migrated[field], old[field])

    def test_missing_token_is_reported(self):
        _, args = self.mapping_args()
        result = self.run_script(*args, token=None)
        self.assertEqual(result.returncode, 1)
        self.assertIn("缺写令牌", result.stderr)
        self.assertEqual(self.new.solutions, [])


if __name__ == "__main__":
    unittest.main()
