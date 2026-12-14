package store

// 方案契约的存储：一个方案一个对象，键 <prefix>/solution/<name>.json（file 与 oss 同布局）。
//
// 契约是 Lite 的内容事实源：改验收标准 = 传 OSS，不发版。

import (
	"encoding/json"
	"fmt"
	"io"
	"os"
	"path/filepath"
	"sort"
	"strings"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

// ---------- file 驱动 ----------

func (fs *fileStore) solutionDir() string {
	return filepath.Join(fs.path, solutionGroup)
}

func (fs *fileStore) solutionPath(name string) string {
	return filepath.Join(fs.solutionDir(), name+".json")
}

// LoadSolution 读取一个方案契约；不存在时返回 ErrNotFound。
func (fs *fileStore) LoadSolution(name string) (*model.Solution, error) {
	if err := validSolution(name); err != nil {
		return nil, err
	}

	fs.mu.RLock()
	defer fs.mu.RUnlock()

	data, err := os.ReadFile(fs.solutionPath(name))
	if err != nil {
		if os.IsNotExist(err) {
			return nil, fmt.Errorf("store: solution %s: %w", name, ErrNotFound)
		}
		return nil, fmt.Errorf("store: read solution %s: %w", name, err)
	}

	var solution model.Solution
	if err := json.Unmarshal(data, &solution); err != nil {
		return nil, fmt.Errorf("store: parse solution %s: %w", name, err)
	}
	return &solution, nil
}

// SaveSolution 写入一个方案契约，整体覆盖。
func (fs *fileStore) SaveSolution(solution *model.Solution) error {
	if err := model.ValidateSolution(solution); err != nil {
		return fmt.Errorf("store: %w", err)
	}

	fs.mu.Lock()
	defer fs.mu.Unlock()

	data, err := json.MarshalIndent(solution, "", "  ")
	if err != nil {
		return fmt.Errorf("store: marshal solution %s: %w", solution.Name, err)
	}
	data = append(data, '\n')

	if err := os.MkdirAll(fs.solutionDir(), 0o755); err != nil {
		return fmt.Errorf("store: mkdir solutions: %w", err)
	}
	target := fs.solutionPath(solution.Name)
	tmp := target + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return fmt.Errorf("store: write solution %s: %w", solution.Name, err)
	}
	if err := os.Rename(tmp, target); err != nil {
		return fmt.Errorf("store: rename solution %s: %w", solution.Name, err)
	}
	return nil
}

// ListSolutions 列出全部方案契约，按 name 排序。
func (fs *fileStore) ListSolutions() ([]*model.Solution, error) {
	fs.mu.RLock()
	defer fs.mu.RUnlock()

	entries, err := os.ReadDir(fs.solutionDir())
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("store: list solutions: %w", err)
	}

	solutions := make([]*model.Solution, 0, len(entries))
	for _, e := range entries {
		if e.IsDir() || !strings.HasSuffix(e.Name(), ".json") {
			continue
		}
		data, err := os.ReadFile(filepath.Join(fs.solutionDir(), e.Name()))
		if err != nil {
			return nil, fmt.Errorf("store: read solution %s: %w", e.Name(), err)
		}
		var solution model.Solution
		if err := json.Unmarshal(data, &solution); err != nil {
			return nil, fmt.Errorf("store: parse solution %s: %w", e.Name(), err)
		}
		solutions = append(solutions, &solution)
	}
	sort.Slice(solutions, func(i, j int) bool { return solutions[i].Name < solutions[j].Name })
	return solutions, nil
}

// DeleteSolution 删除一个方案契约；不存在时返回 ErrNotFound。
func (fs *fileStore) DeleteSolution(name string) error {
	if err := validSolution(name); err != nil {
		return err
	}

	fs.mu.Lock()
	defer fs.mu.Unlock()

	if err := os.Remove(fs.solutionPath(name)); err != nil {
		if os.IsNotExist(err) {
			return fmt.Errorf("store: solution %s: %w", name, ErrNotFound)
		}
		return fmt.Errorf("store: delete solution %s: %w", name, err)
	}
	return nil
}

// ---------- oss 驱动 ----------

func (s *ossStore) solutionPrefix() string {
	return s.rootPrefix() + solutionGroup + "/"
}

func (s *ossStore) solutionKey(name string) string {
	return s.solutionPrefix() + name + ".json"
}

// LoadSolution 读取一个方案对象；不存在时返回 ErrNotFound。
func (s *ossStore) LoadSolution(name string) (*model.Solution, error) {
	if err := validSolution(name); err != nil {
		return nil, err
	}

	key := s.solutionKey(name)
	exists, err := s.client.IsObjectExist(key)
	if err != nil {
		return nil, fmt.Errorf("store: 探测 %s: %w", key, err)
	}
	if !exists {
		return nil, fmt.Errorf("store: solution %s: %w", name, ErrNotFound)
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

	var solution model.Solution
	if err := json.Unmarshal(data, &solution); err != nil {
		return nil, fmt.Errorf("store: 解析 %s: %w", key, err)
	}
	return &solution, nil
}

// SaveSolution 写入一个方案对象。
func (s *ossStore) SaveSolution(solution *model.Solution) error {
	if err := model.ValidateSolution(solution); err != nil {
		return fmt.Errorf("store: %w", err)
	}

	data, err := json.MarshalIndent(solution, "", "  ")
	if err != nil {
		return fmt.Errorf("store: 序列化 solution %s: %w", solution.Name, err)
	}
	if err := s.client.PutObject(s.solutionKey(solution.Name), append(data, '\n')); err != nil {
		return fmt.Errorf("store: 写入 solution %s: %w", solution.Name, err)
	}
	return nil
}

// ListSolutions 列出方案分组下的全部对象（认领目录在 solution/claims/，按分隔符排除）。
func (s *ossStore) ListSolutions() ([]*model.Solution, error) {
	keys, err := s.client.ListKeys(s.solutionPrefix())
	if err != nil {
		return nil, fmt.Errorf("store: 列方案: %w", err)
	}

	prefix := s.solutionPrefix()
	solutions := make([]*model.Solution, 0, len(keys))
	for _, k := range keys {
		name := strings.TrimPrefix(k, prefix)
		if name == "" || strings.Contains(name, "/") || !strings.HasSuffix(name, ".json") {
			continue
		}
		solution, err := s.LoadSolution(strings.TrimSuffix(name, ".json"))
		if err != nil {
			return nil, err
		}
		solutions = append(solutions, solution)
	}
	sort.Slice(solutions, func(i, j int) bool { return solutions[i].Name < solutions[j].Name })
	return solutions, nil
}

// DeleteSolution 删除一个方案对象；不存在时返回 ErrNotFound。
func (s *ossStore) DeleteSolution(name string) error {
	if err := validSolution(name); err != nil {
		return err
	}

	key := s.solutionKey(name)
	exists, err := s.client.IsObjectExist(key)
	if err != nil {
		return fmt.Errorf("store: 探测 %s: %w", key, err)
	}
	if !exists {
		return fmt.Errorf("store: solution %s: %w", name, ErrNotFound)
	}
	if err := s.client.DeleteObject(key); err != nil {
		return fmt.Errorf("store: 删除 %s: %w", key, err)
	}
	return nil
}
