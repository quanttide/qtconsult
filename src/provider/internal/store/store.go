// Package store 承载看板数据的持久化：一个项目一个对象，工作区是对象键的上一级目录。
//
// 两种驱动（Config{Driver, Path}）：
//   - "file"：本地目录（开发与测试）
//   - "oss"： 阿里云 OSS，键 <prefix>/<workspace>/<project>.json
//
// 读方法返回 error：对象存储会失联，「读不到」与「读到了空项目」必须能区分。
package store

import (
	"errors"
	"fmt"
	"strings"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

// ErrNotFound 表示对象不存在。
var ErrNotFound = errors.New("not found")

// Store 是看板数据与认领记录的读写契约。
type Store interface {
	// Load 读取一个项目；不存在时返回 ErrNotFound。
	Load(workspaceID, projectID string) (*model.Project, error)
	// Save 写入一个项目，整体覆盖。
	Save(workspaceID, projectID string, project *model.Project) error
	// ListWorkspaces 列出全部工作区 id，按字典序。
	ListWorkspaces() ([]string, error)
	// ListProjects 列出一个工作区内的项目名，按字典序。
	ListProjects(workspaceID string) ([]string, error)
	// LoadClaim 读取一个认领记录；不存在时返回 ErrNotFound。
	LoadClaim(owner, solution string) (*model.Claim, error)
	// SaveClaim 写入一个认领记录，整体覆盖。
	SaveClaim(claim *model.Claim) error
	// ListClaims 列出某人的全部认领记录，按方案名排序。
	ListClaims(owner string) ([]*model.Claim, error)
	// Close 释放存储资源。
	Close() error
}

// Config 是存储驱动的配置。
type Config struct {
	// Driver 存储驱动："file"（默认）/ "oss"。
	Driver string
	// Path file 驱动为数据目录；oss 驱动为桶名。
	Path string
	// Prefix oss 驱动的对象键前缀，空则直接以工作区为一级目录。
	Prefix string
	// Endpoint oss 驱动的地域端点，如 https://oss-cn-hangzhou.aliyuncs.com。
	Endpoint string
	// AccessKeyID / AccessKeySecret 空则由运行环境注入（容器内走角色）。
	AccessKeyID     string
	AccessKeySecret string
}

// New 按配置创建对应的 Store 实现。
func New(cfg Config) (Store, error) {
	switch strings.ToLower(cfg.Driver) {
	case "", "file", "local":
		return newFileStore(cfg.Path)
	case "oss", "s3":
		return newOSSStore(cfg)
	default:
		return nil, fmt.Errorf("unknown store driver: %q", cfg.Driver)
	}
}
