// Package config 集中化服务配置：默认值写在这里，环境变量逐项覆盖。
package config

import (
	"os"
	"strings"

	"github.com/quanttide/quanttide-auth-toolkit/packages/go/pkg/identity"

	"github.com/quanttide/qtconsult-provider/internal/store"
)

// Config 是服务端全部配置。环境变量沿用迁移前的名字，部署侧无需改注入。
type Config struct {
	// Addr 监听地址，默认 ":8080"。
	Addr string
	// WorkspaceID 非空时只对外暴露该工作区。
	WorkspaceID string
	// Storage 存储驱动：local（开发默认，数据落容器盘随实例回收即失）/ s3。
	// 生产一律 s3：桶名默认 qtconsult-provider，布局见 store 包注释。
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
	// APIBaseURL API 网关基址，派生认领接口唯一的身份上游：身份云 = <base>/qtcloud-auth。
	APIBaseURL string
	// SolutionsBaseURL 方案数据面基址（qtcloud-consult provider）；空则派生 <APIBaseURL>/qtcloud-consult。
	SolutionsBaseURL string
}

// Load 从环境变量加载配置，缺失时使用默认值。
func Load() *Config {
	return &Config{
		Addr:              getEnv("QTCONSULT_ADDR", ":8080"),
		WorkspaceID:       getEnv("QTCONSULT_WORKSPACE_ID", ""),
		Storage:           getEnv("QTCONSULT_STORAGE", "local"),
		DataDir:           getEnv("QTCONSULT_DATA_DIR", "data"),
		FixturesDir:       getEnv("QTCONSULT_FIXTURES_DIR", "../../assets/fixtures"),
		S3Bucket:          getEnv("QTCONSULT_S3_BUCKET", "qtconsult-provider"),
		S3Prefix:          getEnv("QTCONSULT_S3_PREFIX", ""),
		S3Endpoint:        getEnv("QTCONSULT_S3_ENDPOINT_URL", ""),
		S3AccessKeyID:     getEnv("QTCONSULT_S3_ACCESS_KEY_ID", ""),
		S3AccessKeySecret: getEnv("QTCONSULT_S3_SECRET_ACCESS_KEY", ""),
		LogLevel:          getEnv("QTCONSULT_LOG_LEVEL", "info"),
		LogFormat:         getEnv("QTCONSULT_LOG_FORMAT", "text"),
		APIBaseURL:        getEnv("QTCONSULT_API_BASE_URL", "https://api.quanttide.com"),
		SolutionsBaseURL:  getEnv("QTCONSULT_SOLUTIONS_BASE_URL", ""),
	}
}

// AuthBase 身份云基址（qtcloud-auth）；认领与验收判定一律回查它，不本地判定身份。
func (c *Config) AuthBase() string { return identity.AuthBaseURL(c.APIBaseURL) }

// SolutionsBase 方案数据面基址：显式配置优先，空则按 API 网关基址派生。
func (c *Config) SolutionsBase() string {
	if base := strings.TrimRight(c.SolutionsBaseURL, "/"); base != "" {
		return base
	}
	return strings.TrimRight(c.APIBaseURL, "/") + "/qtcloud-consult"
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
