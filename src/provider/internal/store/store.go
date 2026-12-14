// Package store 承载业务数据的持久化：看板与方案认领两块，都按业务域分组落键。
//
// 桶布局与 qtclass provider 同一惯例（桶名 <应用>-provider，桶内按业务域分组）：
//
//	<prefix>/board/<workspace>/<project>.json         交付看板
//	<prefix>/solution/<name>.json                     方案契约（标题/描述/正文四段）
//	<prefix>/solution/claims/<owner>/<solution>.json   方案认领与判定
//	<prefix>/feedback/<id>.json                      实施反馈（效果/成果/问题）
//
// 两种驱动（Config{Driver, Path}）：
//   - "file"：本地目录（开发与测试），布局与桶内同构
//   - "oss"： 阿里云 OSS（生产）
//
// 读方法返回 error：对象存储会失联，「读不到」与「读到了空项目」必须能区分。
// 分组成型之前的老键（<prefix>/<workspace>/<project>.json）仍可读，写入一律用新键。
package store

import (
	"errors"
	"fmt"
	"strings"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

// ErrNotFound 表示对象不存在。
var ErrNotFound = errors.New("not found")

// 业务域分组：桶内的一级目录。
const (
	// boardGroup 交付看板（工作区 / 项目 / 任务卡）。
	boardGroup = "board"
	// solutionGroup 方案认领与验收判定，认领记录在 solutionGroup/claims/ 下。
	solutionGroup = "solution"
	// claimsDir 认领记录在 solutionGroup 下的二级目录。
	claimsDir = "claims"
	// feedbackGroup 实施反馈：一条反馈一个对象，按 id 定键，不按方案分目录——
	// 详情按 id 直取，列表规模小，按方案过滤在读取时做。
	feedbackGroup = "feedback"
)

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
	// ListAllClaims 列出全部认领记录（管理面用），按 owner、方案名排序。
	ListAllClaims() ([]*model.Claim, error)
	// LoadSolution 读取一个方案契约；不存在时返回 ErrNotFound。
	LoadSolution(name string) (*model.Solution, error)
	// SaveSolution 写入一个方案契约，整体覆盖。
	SaveSolution(solution *model.Solution) error
	// DeleteSolution 删除一个方案契约；不存在时返回 ErrNotFound。
	DeleteSolution(name string) error
	// ListSolutions 列出全部方案契约，按 name 排序。
	ListSolutions() ([]*model.Solution, error)
	// SaveFeedback 写入一条实施反馈，整体覆盖。
	SaveFeedback(feedback *model.Feedback) error
	// LoadFeedback 读取一条实施反馈；不存在时返回 ErrNotFound。
	LoadFeedback(id string) (*model.Feedback, error)
	// ListFeedbacks 列出实施反馈，按提交时间倒序；solution 非空时只取该方案的。
	ListFeedbacks(solution string) ([]*model.Feedback, error)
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
