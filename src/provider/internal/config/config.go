// Package config 集中化服务配置：默认值写在这里，环境变量逐项覆盖。
package config

import (
	"os"

	"github.com/quanttide/qtconsult-provider/internal/store"
)

// Config 是服务端全部配置。环境变量沿用迁移前的名字，部署侧无需改注入。
type Config struct {
	// Addr 监听地址，默认 ":8080"。
	Addr string
	// APIToken 写操作令牌；为空表示不鉴权。
	APIToken string
	// WorkspaceID 非空时只对外暴露该工作区。
	WorkspaceID string
	// Storage 存储驱动：local（默认）/ s3。
	Storage string
	// DataDir local 驱动的数据目录。
	DataDir string
	// FixturesDir 启动时导入的样例数据目录；为空则跳过。
	FixturesDir string
	// S3Bucket / S3Prefix s3 驱动的桶名与对象键前缀。
	S3Bucket string
	S3Prefix string
	// S3Endpoint OSS 地域端点；为空取默认 endpoint。
	S3Endpoint string
	// 空则由运行环境注入（OSS_ACCESS_KEY_ID / FC 角色）。
	S3AccessKeyID     string
	S3AccessKeySecret string
	// LogLevel debug / info / warn / error。
	LogLevel string
	// LogFormat text / json（容器里用 json）。
	LogFormat string
}

// Load 从环境变量加载配置，缺失时使用默认值。
func Load() *Config {
	return &Config{
		Addr:              getEnv("QTCONSULT_ADDR", ":8080"),
		APIToken:          getEnv("QTCONSULT_API_TOKEN", ""),
		WorkspaceID:       getEnv("QTCONSULT_WORKSPACE_ID", ""),
		Storage:           getEnv("QTCONSULT_STORAGE", "local"),
		DataDir:           getEnv("QTCONSULT_DATA_DIR", "data"),
		FixturesDir:       getEnv("QTCONSULT_FIXTURES_DIR", "../../assets/fixtures"),
		S3Bucket:          getEnv("QTCONSULT_S3_BUCKET", ""),
		S3Prefix:          getEnv("QTCONSULT_S3_PREFIX", ""),
		S3Endpoint:        getEnv("QTCONSULT_S3_ENDPOINT_URL", ""),
		S3AccessKeyID:     getEnv("QTCONSULT_S3_ACCESS_KEY_ID", ""),
		S3AccessKeySecret: getEnv("QTCONSULT_S3_SECRET_ACCESS_KEY", ""),
		LogLevel:          getEnv("QTCONSULT_LOG_LEVEL", "info"),
		LogFormat:         getEnv("QTCONSULT_LOG_FORMAT", "text"),
	}
}

// StoreConfig 把服务配置映射成存储驱动配置：local 用数据目录，s3 用桶名。
func (c *Config) StoreConfig() store.Config {
	path := c.DataDir
	if isObjectStorage(c.Storage) {
		path = c.S3Bucket
	}
	return store.Config{
		Driver:          c.Storage,
		Path:            path,
		Prefix:          c.S3Prefix,
		Endpoint:        c.S3Endpoint,
		AccessKeyID:     c.S3AccessKeyID,
		AccessKeySecret: c.S3AccessKeySecret,
	}
}

// isObjectStorage 判断是否为对象存储驱动。
func isObjectStorage(driver string) bool {
	return driver == "s3" || driver == "oss"
}

// getEnv 读取环境变量，空值回落到默认值。
func getEnv(key, fallback string) string {
	if v := os.Getenv(key); v != "" {
		return v
	}
	return fallback
}
