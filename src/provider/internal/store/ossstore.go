package store

// oss 驱动：一个项目一个对象，键 <prefix>/board/<workspace>/<project>.json。
//
// 键布局与迁移前的 S3 兼容实现一致（prefix 缺省时直接以工作区为一级目录），
// 桶里已有的对象不用搬家。凭证与 endpoint 对齐 qtclass provider 的 OSS 接入方式：
//   - endpoint：QTCONSULT_OSS_ENDPOINT，缺省 https://oss-cn-hangzhou.aliyuncs.com
//   - 凭证：本地 OSS_ACCESS_KEY_ID/SECRET；FC 上由函数角色注入
//     ALIBABA_CLOUD_ACCESS_KEY_ID/SECRET 与 ALIBABA_CLOUD_SECURITY_TOKEN

import (
	"bytes"
	"encoding/json"
	"fmt"
	"io"
	"os"
	"sort"
	"strings"

	"github.com/aliyun/aliyun-oss-go-sdk/oss"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

// objectStore 是对象存储的最小面：生产由 OSS 桶实现，测试用内存假桶。
type objectStore interface {
	// IsObjectExist 探测对象是否存在。
	IsObjectExist(key string) (bool, error)
	// GetObject 读取对象，调用方负责关闭。
	GetObject(key string) (io.ReadCloser, error)
	// PutObject 整体覆盖写入对象。
	PutObject(key string, data []byte) error
	// DeleteObject 删除对象；OSS 删除幂等，对象不存在也返回成功，存在性由调用方先探测。
	DeleteObject(key string) error
	// ListCommonPrefixes 列出 prefix 下的一级「目录」（带尾部 "/"）。
	ListCommonPrefixes(prefix string) ([]string, error)
	// ListKeys 列出 prefix 下的全部对象键。
	ListKeys(prefix string) ([]string, error)
}

type ossStore struct {
	client objectStore
	prefix string
}

func newOSSStore(cfg Config) (*ossStore, error) {
	if cfg.Path == "" {
		return nil, fmt.Errorf("store: oss 桶名为空（Config.Path 需给桶名）")
	}
	bucket, err := newOSSBucket(cfg)
	if err != nil {
		return nil, err
	}
	return newOSSStoreWith(cfg.Prefix, bucket), nil
}

func newOSSStoreWith(prefix string, client objectStore) *ossStore {
	return &ossStore{client: client, prefix: strings.Trim(prefix, "/")}
}

// key 是项目对象键：<prefix>/board/<workspace>/<project>.json。
func (s *ossStore) key(workspaceID, projectID string) string {
	return s.projectPrefix(workspaceID) + projectID + ".json"
}

// legacyKey 是分组成型之前的老键：<prefix>/<workspace>/<project>.json。
func (s *ossStore) legacyKey(workspaceID, projectID string) string {
	return s.rootPrefix() + workspaceID + "/" + projectID + ".json"
}

// rootPrefix 是桶内前缀根，带尾部 "/"。
func (s *ossStore) rootPrefix() string {
	if s.prefix == "" {
		return ""
	}
	return s.prefix + "/"
}

// workspacePrefix 是列工作区时的前缀（看板分组），带尾部 "/" 以便按分隔符分组。
func (s *ossStore) workspacePrefix() string {
	return s.rootPrefix() + boardGroup + "/"
}

// projectPrefix 是列项目时的前缀。
func (s *ossStore) projectPrefix(workspaceID string) string {
	return s.workspacePrefix() + workspaceID + "/"
}

// Load 读取一个项目对象；不存在时返回 ErrNotFound。
func (s *ossStore) Load(workspaceID, projectID string) (*model.Project, error) {
	key := s.key(workspaceID, projectID)

	exists, err := s.client.IsObjectExist(key)
	if err != nil {
		return nil, fmt.Errorf("store: 探测 %s: %w", key, err)
	}
	if !exists {
		// 老键仍在桶里：读得到就继续用，写入一律落新键
		key = s.legacyKey(workspaceID, projectID)
		exists, err = s.client.IsObjectExist(key)
		if err != nil {
			return nil, fmt.Errorf("store: 探测 %s: %w", key, err)
		}
		if !exists {
			return nil, fmt.Errorf("store: %s/%s: %w", workspaceID, projectID, ErrNotFound)
		}
	}

	body, err := s.client.GetObject(key)
	if err != nil {
		return nil, fmt.Errorf("store: 读取 %s: %w", key, err)
	}
	defer body.Close()

	data, err := io.ReadAll(body)
	if err != nil {
		return nil, fmt.Errorf("store: 读取 %s: %w", key, err)
	}

	var project model.Project
	if err := json.Unmarshal(data, &project); err != nil {
		return nil, fmt.Errorf("store: 解析 %s: %w", key, err)
	}
	if project.WorkspaceID == "" {
		project.WorkspaceID = workspaceID
	}
	return &project, nil
}

// Save 写入一个项目对象。
func (s *ossStore) Save(workspaceID, projectID string, project *model.Project) error {
	data, err := json.MarshalIndent(project, "", "  ")
	if err != nil {
		return fmt.Errorf("store: 序列化 %s/%s: %w", workspaceID, projectID, err)
	}
	if err := s.client.PutObject(s.key(workspaceID, projectID), append(data, '\n')); err != nil {
		return fmt.Errorf("store: 写入 %s/%s: %w", workspaceID, projectID, err)
	}
	return nil
}

// ListWorkspaces 列出一级目录，跳过隐藏目录。
func (s *ossStore) ListWorkspaces() ([]string, error) {
	prefixes, err := s.client.ListCommonPrefixes(s.workspacePrefix())
	if err != nil {
		return nil, fmt.Errorf("store: 列工作区: %w", err)
	}

	ids := make([]string, 0, len(prefixes))
	for _, p := range prefixes {
		id := strings.TrimSuffix(strings.TrimPrefix(p, s.workspacePrefix()), "/")
		if id == "" || strings.HasPrefix(id, ".") {
			continue
		}
		ids = append(ids, id)
	}
	sort.Strings(ids)
	return ids, nil
}

// ListProjects 列出工作区下的 *.json 对象键。
func (s *ossStore) ListProjects(workspaceID string) ([]string, error) {
	keys, err := s.client.ListKeys(s.projectPrefix(workspaceID))
	if err != nil {
		return nil, fmt.Errorf("store: 列项目 %s: %w", workspaceID, err)
	}

	prefix := s.projectPrefix(workspaceID)
	names := make([]string, 0, len(keys))
	for _, k := range keys {
		name := strings.TrimPrefix(k, prefix)
		if name == "" || strings.Contains(name, "/") || !strings.HasSuffix(name, ".json") {
			continue
		}
		names = append(names, strings.TrimSuffix(name, ".json"))
	}
	sort.Strings(names)
	return names, nil
}

// Close OSS 客户端无需释放资源。
func (s *ossStore) Close() error { return nil }

// ossBucket 用 OSS 桶实现 objectStore，把分页收在这一层。
type ossBucket struct {
	bucket *oss.Bucket
}

func newOSSBucket(cfg Config) (*ossBucket, error) {
	endpoint := cfg.Endpoint
	if endpoint == "" {
		endpoint = firstEnv("QTCONSULT_OSS_ENDPOINT", "https://oss-cn-hangzhou.aliyuncs.com")
	}
	ak, sk := cfg.AccessKeyID, cfg.AccessKeySecret
	if ak == "" || sk == "" {
		ak = firstEnv("OSS_ACCESS_KEY_ID", "ALIBABA_CLOUD_ACCESS_KEY_ID")
		sk = firstEnv("OSS_ACCESS_KEY_SECRET", "ALIBABA_CLOUD_ACCESS_KEY_SECRET")
	}
	if ak == "" || sk == "" {
		// 启动即失败：宁可起不来，也不要带病上线后每个请求都 403
		return nil, fmt.Errorf("store: OSS 凭证未配置（OSS_ACCESS_KEY_ID/SECRET 或 FC 角色注入）")
	}

	opts := make([]oss.ClientOption, 0, 1)
	if tok := firstEnv("ALIBABA_CLOUD_SECURITY_TOKEN", "ALIBABA_CLOUD_SESSION_TOKEN"); tok != "" {
		opts = append(opts, oss.SecurityToken(tok))
	}
	client, err := oss.New(endpoint, ak, sk, opts...)
	if err != nil {
		return nil, fmt.Errorf("store: 创建 OSS 客户端: %w", err)
	}
	bucket, err := client.Bucket(cfg.Path)
	if err != nil {
		return nil, fmt.Errorf("store: 取桶 %s: %w", cfg.Path, err)
	}
	return &ossBucket{bucket: bucket}, nil
}

func (b *ossBucket) IsObjectExist(key string) (bool, error) { return b.bucket.IsObjectExist(key) }

func (b *ossBucket) GetObject(key string) (io.ReadCloser, error) { return b.bucket.GetObject(key) }

func (b *ossBucket) PutObject(key string, data []byte) error {
	return b.bucket.PutObject(key, bytes.NewReader(data))
}

func (b *ossBucket) DeleteObject(key string) error { return b.bucket.DeleteObject(key) }

func (b *ossBucket) ListCommonPrefixes(prefix string) ([]string, error) {
	var out []string
	marker := ""
	for {
		res, err := b.bucket.ListObjects(oss.Prefix(prefix), oss.Delimiter("/"), oss.Marker(marker))
		if err != nil {
			return nil, err
		}
		out = append(out, res.CommonPrefixes...)
		if !res.IsTruncated {
			return out, nil
		}
		marker = res.NextMarker
		if marker == "" {
			return out, nil
		}
	}
}

func (b *ossBucket) ListKeys(prefix string) ([]string, error) {
	var out []string
	marker := ""
	for {
		res, err := b.bucket.ListObjects(oss.Prefix(prefix), oss.Marker(marker))
		if err != nil {
			return nil, err
		}
		for _, obj := range res.Objects {
			out = append(out, obj.Key)
		}
		if !res.IsTruncated {
			return out, nil
		}
		marker = res.NextMarker
		if marker == "" {
			return out, nil
		}
	}
}

// firstEnv 依次读取环境变量，取第一个非空值。
func firstEnv(keys ...string) string {
	for _, k := range keys {
		if v := os.Getenv(k); v != "" {
			return v
		}
	}
	return ""
}
