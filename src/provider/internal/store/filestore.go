package store

import (
	"encoding/json"
	"errors"
	"fmt"
	"os"
	"path/filepath"
	"sort"
	"strings"
	"sync"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

// fileStore 是 Store 的本地目录实现：{path}/{workspace}/{project}.json。
type fileStore struct {
	mu   sync.RWMutex
	path string
}

func newFileStore(path string) (*fileStore, error) {
	if path == "" {
		path = "data"
	}
	abs, err := filepath.Abs(path)
	if err != nil {
		return nil, fmt.Errorf("store: resolve path: %w", err)
	}
	if err := os.MkdirAll(abs, 0o755); err != nil {
		return nil, fmt.Errorf("store: create dir: %w", err)
	}
	return &fileStore{path: abs}, nil
}

func (fs *fileStore) projectPath(workspaceID, projectID string) string {
	return filepath.Join(fs.path, boardGroup, workspaceID, projectID+".json")
}

// legacyProjectPath 是分组成型之前的老路径：<path>/<workspace>/<project>.json。
func (fs *fileStore) legacyProjectPath(workspaceID, projectID string) string {
	return filepath.Join(fs.path, workspaceID, projectID+".json")
}

// boardDir 是看板分组的根目录。
func (fs *fileStore) boardDir() string { return filepath.Join(fs.path, boardGroup) }

// Load 读取一个项目文件。
func (fs *fileStore) Load(workspaceID, projectID string) (*model.Project, error) {
	fs.mu.RLock()
	defer fs.mu.RUnlock()

	data, err := os.ReadFile(fs.projectPath(workspaceID, projectID))
	if err != nil {
		if !os.IsNotExist(err) {
			return nil, fmt.Errorf("store: read %s/%s: %w", workspaceID, projectID, err)
		}
		// 老目录里的对象继续可读；写入一律落到分组后的新路径
		data, err = os.ReadFile(fs.legacyProjectPath(workspaceID, projectID))
		if err != nil {
			if os.IsNotExist(err) {
				return nil, fmt.Errorf("store: %s/%s: %w", workspaceID, projectID, ErrNotFound)
			}
			return nil, fmt.Errorf("store: read %s/%s: %w", workspaceID, projectID, err)
		}
	}

	var project model.Project
	if err := json.Unmarshal(data, &project); err != nil {
		return nil, fmt.Errorf("store: parse %s/%s: %w", workspaceID, projectID, err)
	}
	if project.WorkspaceID == "" {
		project.WorkspaceID = workspaceID
	}
	return &project, nil
}

// Save 写入一个项目文件：先写临时文件再改名，半截写入不会留在原地。
func (fs *fileStore) Save(workspaceID, projectID string, project *model.Project) error {
	fs.mu.Lock()
	defer fs.mu.Unlock()

	data, err := json.MarshalIndent(project, "", "  ")
	if err != nil {
		return fmt.Errorf("store: marshal %s/%s: %w", workspaceID, projectID, err)
	}
	data = append(data, '\n')

	target := fs.projectPath(workspaceID, projectID)
	if err := os.MkdirAll(filepath.Dir(target), 0o755); err != nil {
		return fmt.Errorf("store: mkdir %s: %w", workspaceID, err)
	}
	tmp := target + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return fmt.Errorf("store: write %s/%s: %w", workspaceID, projectID, err)
	}
	if err := os.Rename(tmp, target); err != nil {
		return fmt.Errorf("store: rename %s/%s: %w", workspaceID, projectID, err)
	}
	return nil
}

// ListWorkspaces 列出数据目录下的子目录，跳过隐藏目录。
func (fs *fileStore) ListWorkspaces() ([]string, error) {
	fs.mu.RLock()
	defer fs.mu.RUnlock()

	entries, err := os.ReadDir(fs.boardDir())
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("store: list workspaces: %w", err)
	}

	ids := make([]string, 0, len(entries))
	for _, e := range entries {
		if !e.IsDir() || strings.HasPrefix(e.Name(), ".") {
			continue
		}
		ids = append(ids, e.Name())
	}
	sort.Strings(ids)
	return ids, nil
}

// ListProjects 列出一个工作区目录下的 *.json，跳过隐藏文件与非 JSON 文件。
func (fs *fileStore) ListProjects(workspaceID string) ([]string, error) {
	fs.mu.RLock()
	defer fs.mu.RUnlock()

	entries, err := os.ReadDir(filepath.Join(fs.boardDir(), workspaceID))
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("store: list projects %s: %w", workspaceID, err)
	}

	names := make([]string, 0, len(entries))
	for _, e := range entries {
		if e.IsDir() || strings.HasPrefix(e.Name(), ".") || !strings.HasSuffix(e.Name(), ".json") {
			continue
		}
		names = append(names, strings.TrimSuffix(e.Name(), ".json"))
	}
	sort.Strings(names)
	return names, nil
}

// Close 本地目录无需释放资源。
func (fs *fileStore) Close() error { return nil }

// DataDir 返回数据目录的绝对路径（供一次性数据迁移使用）。
func (fs *fileStore) DataDir() string { return fs.path }

// IsNotFound 判断错误是否为对象不存在。
func IsNotFound(err error) bool { return errors.Is(err, ErrNotFound) }
