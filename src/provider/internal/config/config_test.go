package config

import (
	"testing"

	"github.com/quanttide/qtconsult-provider/internal/store"
)

func TestDefaults(t *testing.T) {
	cfg := Load()

	if cfg.Addr != ":8080" {
		t.Fatalf("默认监听地址应为 :8080，实际 %q", cfg.Addr)
	}
	if cfg.Storage != "local" || cfg.DataDir != "data" {
		t.Fatalf("默认存储应为本地目录，实际 %q %q", cfg.Storage, cfg.DataDir)
	}
	if cfg.LogLevel != "info" || cfg.LogFormat != "text" {
		t.Fatalf("默认日志配置不对：%q %q", cfg.LogLevel, cfg.LogFormat)
	}
	if got := cfg.SolutionsBase(); got != "https://api.quanttide.com/qtcloud-consult" {
		t.Fatalf("默认数据面应由网关基址派生：%q", got)
	}
}

func TestEnvOverride(t *testing.T) {
	t.Setenv("QTCONSULT_ADDR", ":9000")
	t.Setenv("QTCONSULT_WORKSPACE_ID", "workspace1")
	t.Setenv("QTCONSULT_STORAGE", "s3")
	t.Setenv("QTCONSULT_S3_BUCKET", "qtconsult-provider")
	t.Setenv("QTCONSULT_S3_PREFIX", "platform")
	t.Setenv("QTCONSULT_LOG_FORMAT", "json")
	t.Setenv("QTCONSULT_SOLUTIONS_BASE_URL", "http://127.0.0.1:18282/")

	cfg := Load()
	if cfg.Addr != ":9000" || cfg.WorkspaceID != "workspace1" {
		t.Fatalf("环境变量未生效：%+v", cfg)
	}
	if cfg.Storage != "s3" || cfg.LogFormat != "json" {
		t.Fatalf("存储与日志环境变量未生效：%+v", cfg)
	}
	if got := cfg.SolutionsBase(); got != "http://127.0.0.1:18282" {
		t.Fatalf("显式数据面基址应覆盖派生：%q", got)
	}
}

func TestStoreConfigMapping(t *testing.T) {
	local := &Config{Storage: "local", DataDir: "/tmp/qtconsult"}
	if got := local.StoreConfig(); got.Driver != "local" || got.Path != "/tmp/qtconsult" {
		t.Fatalf("本地驱动应使用数据目录：%+v", got)
	}

	object := &Config{
		Storage:           "s3",
		DataDir:           "/tmp/qtconsult",
		S3Bucket:          "bucket",
		S3Prefix:          "platform",
		S3Endpoint:        "https://oss-cn-hangzhou.aliyuncs.com",
		S3AccessKeyID:     "ak",
		S3AccessKeySecret: "sk",
	}
	got := object.StoreConfig()
	if got.Path != "bucket" || got.Prefix != "platform" || got.AccessKeyID != "ak" {
		t.Fatalf("对象存储驱动应使用桶名与前缀：%+v", got)
	}
	if _, err := store.New(store.Config{Driver: "unknown"}); err == nil {
		t.Fatalf("未知驱动应当报错")
	}
}
