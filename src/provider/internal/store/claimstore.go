package store

// 认领记录的存储：一个认领人一个目录，一个方案一个对象。
//
// 键布局 <prefix>/solution/claims/<owner>/<solution>.json，file 与 oss 两种驱动同布局。
// owner 来自身份云 sub，落键前一律过 validOwner 校验——不拿外部字符串直接拼路径。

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

// validOwner 只接受不含路径分隔符与上跳段的标识。
func validOwner(owner string) error {
	if owner == "" {
		return fmt.Errorf("store: owner is required")
	}
	if strings.ContainsAny(owner, `/\`) || owner == "." || owner == ".." {
		return fmt.Errorf("store: invalid owner %q", owner)
	}
	return nil
}

// validSolution 只接受不含路径分隔符的标识。
func validSolution(solution string) error {
	if solution == "" {
		return fmt.Errorf("store: solution is required")
	}
	if strings.ContainsAny(solution, `/\`) || solution == "." || solution == ".." {
		return fmt.Errorf("store: invalid solution %q", solution)
	}
	return nil
}

// ---------- file 驱动 ----------

func (fs *fileStore) claimDir(owner string) string {
	return filepath.Join(fs.path, solutionGroup, claimsDir, owner)
}

func (fs *fileStore) claimPath(owner, solution string) string {
	return filepath.Join(fs.claimDir(owner), solution+".json")
}

// LoadClaim 读取一个认领记录；不存在时返回 ErrNotFound。
func (fs *fileStore) LoadClaim(owner, solution string) (*model.Claim, error) {
	if err := validOwner(owner); err != nil {
		return nil, err
	}
	if err := validSolution(solution); err != nil {
		return nil, err
	}

	fs.mu.RLock()
	defer fs.mu.RUnlock()

	data, err := os.ReadFile(fs.claimPath(owner, solution))
	if err != nil {
		if os.IsNotExist(err) {
			return nil, fmt.Errorf("store: claim %s/%s: %w", owner, solution, ErrNotFound)
		}
		return nil, fmt.Errorf("store: read claim %s/%s: %w", owner, solution, err)
	}

	var claim model.Claim
	if err := json.Unmarshal(data, &claim); err != nil {
		return nil, fmt.Errorf("store: parse claim %s/%s: %w", owner, solution, err)
	}
	return &claim, nil
}

// SaveClaim 写入一个认领记录，整体覆盖。
func (fs *fileStore) SaveClaim(claim *model.Claim) error {
	if err := claim.Validate(); err != nil {
		return fmt.Errorf("store: %w", err)
	}
	if err := validOwner(claim.Owner); err != nil {
		return err
	}

	fs.mu.Lock()
	defer fs.mu.Unlock()

	data, err := json.MarshalIndent(claim, "", "  ")
	if err != nil {
		return fmt.Errorf("store: marshal claim %s: %w", claim.Solution, err)
	}
	data = append(data, '\n')

	dir := fs.claimDir(claim.Owner)
	if err := os.MkdirAll(dir, 0o755); err != nil {
		return fmt.Errorf("store: mkdir claim %s: %w", claim.Owner, err)
	}
	target := fs.claimPath(claim.Owner, claim.Solution)
	tmp := target + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return fmt.Errorf("store: write claim %s: %w", claim.Solution, err)
	}
	if err := os.Rename(tmp, target); err != nil {
		return fmt.Errorf("store: rename claim %s: %w", claim.Solution, err)
	}
	return nil
}

// ListClaims 列出某人的全部认领记录，按方案名排序。
func (fs *fileStore) ListClaims(owner string) ([]*model.Claim, error) {
	if err := validOwner(owner); err != nil {
		return nil, err
	}

	fs.mu.RLock()
	defer fs.mu.RUnlock()

	return fs.listClaimsUnlocked(owner)
}

// listClaimsUnlocked 是不带锁的读取，供 ListClaims 与 ListAllClaims 复用（调用方已持锁）。
func (fs *fileStore) listClaimsUnlocked(owner string) ([]*model.Claim, error) {
	entries, err := os.ReadDir(fs.claimDir(owner))
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("store: list claims %s: %w", owner, err)
	}

	claims := make([]*model.Claim, 0, len(entries))
	for _, e := range entries {
		if e.IsDir() || !strings.HasSuffix(e.Name(), ".json") {
			continue
		}
		data, err := os.ReadFile(filepath.Join(fs.claimDir(owner), e.Name()))
		if err != nil {
			return nil, fmt.Errorf("store: read claim %s: %w", e.Name(), err)
		}
		var claim model.Claim
		if err := json.Unmarshal(data, &claim); err != nil {
			return nil, fmt.Errorf("store: parse claim %s: %w", e.Name(), err)
		}
		claims = append(claims, &claim)
	}
	sort.Slice(claims, func(i, j int) bool { return claims[i].Solution < claims[j].Solution })
	return claims, nil
}

// ListAllClaims 列出全部认领记录：file 驱动扫 claims 目录下的 owner 子目录。
func (fs *fileStore) ListAllClaims() ([]*model.Claim, error) {
	fs.mu.RLock()
	defer fs.mu.RUnlock()

	root := filepath.Join(fs.path, solutionGroup, claimsDir)
	entries, err := os.ReadDir(root)
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("store: list all claims: %w", err)
	}

	claims := make([]*model.Claim, 0, len(entries))
	for _, e := range entries {
		if !e.IsDir() {
			continue
		}
		rows, err := fs.listClaimsUnlocked(e.Name())
		if err != nil {
			return nil, err
		}
		claims = append(claims, rows...)
	}
	return claims, nil
}

// ---------- oss 驱动 ----------

func (s *ossStore) claimPrefix(owner string) string {
	parts := make([]string, 0, 3)
	if s.prefix != "" {
		parts = append(parts, s.prefix)
	}
	parts = append(parts, solutionGroup, claimsDir, owner)
	return strings.Join(parts, "/") + "/"
}

func (s *ossStore) claimKey(owner, solution string) string {
	return s.claimPrefix(owner) + solution + ".json"
}

// LoadClaim 读取一个认领对象；不存在时返回 ErrNotFound。
func (s *ossStore) LoadClaim(owner, solution string) (*model.Claim, error) {
	if err := validOwner(owner); err != nil {
		return nil, err
	}
	if err := validSolution(solution); err != nil {
		return nil, err
	}

	key := s.claimKey(owner, solution)
	exists, err := s.client.IsObjectExist(key)
	if err != nil {
		return nil, fmt.Errorf("store: 探测 %s: %w", key, err)
	}
	if !exists {
		return nil, fmt.Errorf("store: claim %s/%s: %w", owner, solution, ErrNotFound)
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

	var claim model.Claim
	if err := json.Unmarshal(data, &claim); err != nil {
		return nil, fmt.Errorf("store: 解析 %s: %w", key, err)
	}
	return &claim, nil
}

// SaveClaim 写入一个认领对象。
func (s *ossStore) SaveClaim(claim *model.Claim) error {
	if err := claim.Validate(); err != nil {
		return fmt.Errorf("store: %w", err)
	}
	if err := validOwner(claim.Owner); err != nil {
		return err
	}

	data, err := json.MarshalIndent(claim, "", "  ")
	if err != nil {
		return fmt.Errorf("store: 序列化 claim %s: %w", claim.Solution, err)
	}
	if err := s.client.PutObject(s.claimKey(claim.Owner, claim.Solution), append(data, '\n')); err != nil {
		return fmt.Errorf("store: 写入 claim %s: %w", claim.Solution, err)
	}
	return nil
}

// ListAllClaims 列出认领分组下的全部对象：先列 owner 一级目录，再逐个列对象。
func (s *ossStore) ListAllClaims() ([]*model.Claim, error) {
	root := s.rootPrefix() + solutionGroup + "/" + claimsDir + "/"
	prefixes, err := s.client.ListCommonPrefixes(root)
	if err != nil {
		return nil, fmt.Errorf("store: 列认领目录: %w", err)
	}

	claims := make([]*model.Claim, 0, len(prefixes))
	for _, p := range prefixes {
		owner := strings.TrimSuffix(strings.TrimPrefix(p, root), "/")
		if owner == "" {
			continue
		}
		rows, err := s.ListClaims(owner)
		if err != nil {
			return nil, err
		}
		claims = append(claims, rows...)
	}
	sort.Slice(claims, func(i, j int) bool {
		if claims[i].Owner != claims[j].Owner {
			return claims[i].Owner < claims[j].Owner
		}
		return claims[i].Solution < claims[j].Solution
	})
	return claims, nil
}

// ListClaims 列出某人认领目录下的全部对象。
func (s *ossStore) ListClaims(owner string) ([]*model.Claim, error) {
	if err := validOwner(owner); err != nil {
		return nil, err
	}

	prefix := s.claimPrefix(owner)
	keys, err := s.client.ListKeys(prefix)
	if err != nil {
		return nil, fmt.Errorf("store: 列认领 %s: %w", owner, err)
	}

	claims := make([]*model.Claim, 0, len(keys))
	for _, k := range keys {
		name := strings.TrimPrefix(k, prefix)
		if name == "" || strings.Contains(name, "/") || !strings.HasSuffix(name, ".json") {
			continue
		}
		claim, err := s.LoadClaim(owner, strings.TrimSuffix(name, ".json"))
		if err != nil {
			return nil, err
		}
		claims = append(claims, claim)
	}
	sort.Slice(claims, func(i, j int) bool { return claims[i].Solution < claims[j].Solution })
	return claims, nil
}
