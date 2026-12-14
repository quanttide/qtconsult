import os
import sys

import oss2


access_key_id = os.environ.get("ALIYUN_ACCESS_KEY_ID")
access_key_secret = os.environ.get("ALIYUN_ACCESS_KEY_SECRET")

if not access_key_id or not access_key_secret:
    print("Error: ALIYUN_ACCESS_KEY_ID or ALIYUN_ACCESS_KEY_SECRET not set")
    sys.exit(1)

auth = oss2.Auth(access_key_id, access_key_secret)
bucket = oss2.Bucket(auth, "oss-cn-hangzhou.aliyuncs.com", "qtconsult-studio")

local_dir = "build/web"

# 缓存策略：入口文件必须每次回源，带 hash 的产物与 canvaskit 长缓存。
# Flutter 的 main.dart.js 与 flutter_bootstrap.js 文件名不带 hash，故归入口文件一类；
# 部署工作流会另生成带 commit hash 的入口文件，index.html 引用带 hash 的 bootstrap。
NO_CACHE = {
    "index.html",
    "flutter_service_worker.js",
    "version.json",
    "manifest.json",
    "main.dart.js",
    "flutter_bootstrap.js",
    "flutter.js",
    "assets/AssetManifest.bin",
    "assets/AssetManifest.bin.json",
    "assets/FontManifest.json",
}


def cache_control(oss_path: str) -> str:
    if oss_path in NO_CACHE:
        return "no-cache"
    if oss_path.endswith(".html"):
        return "no-cache"
    return "public, max-age=31536000"


files_to_upload = []
for root, dirs, files in os.walk(local_dir):
    for file in files:
        local_path = os.path.join(root, file)
        oss_path = os.path.relpath(local_path, local_dir).replace(os.sep, "/")
        files_to_upload.append((oss_path, local_path))

# index.html 最后上传：入口换新前，旧入口仍能对上已上传的资源。
files_to_upload.sort(key=lambda item: (item[0] == "index.html", item[0]))

for oss_path, local_file in files_to_upload:
    bucket.put_object_from_file(
        oss_path, local_file, headers={"Cache-Control": cache_control(oss_path)}
    )
    print(f"Uploaded: {oss_path}", flush=True)

print("Done!")
