package store

// 实施反馈的存储：一条反馈一个对象，键 <prefix>/feedback/<id>.json（file 与 oss 同布局）。
//
// 不按方案分目录：详情按 id 直取，列表规模小，按方案过滤在读取时做（见 feedbackGroup 注释）。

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

// validFeedbackID 校验反馈 id 可安全用作路径片段。id 由服务端生成
// （时间前缀 + 随机十六进制），这里只挡穿越与空值。
func validFeedbackID(id string) error {
	if id == "" {
		return fmt.Errorf("store: feedback id is required")
	}
	if strings.ContainsAny(id, `/\`) || id == "." || id == ".." {
		return fmt.Errorf("store: invalid feedback id %q", id)
	}
	return nil
}

// ---------- file 驱动 ----------

func (fs *fileStore) feedbackDir() string {
	return filepath.Join(fs.path, feedbackGroup)
}

func (fs *fileStore) feedbackPath(id string) string {
	return filepath.Join(fs.feedbackDir(), id+".json")
}

// LoadFeedback 读取一条实施反馈；不存在时返回 ErrNotFound。
func (fs *fileStore) LoadFeedback(id string) (*model.Feedback, error) {
	if err := validFeedbackID(id); err != nil {
		return nil, err
	}

	fs.mu.RLock()
	defer fs.mu.RUnlock()

	data, err := os.ReadFile(fs.feedbackPath(id))
	if err != nil {
		if os.IsNotExist(err) {
			return nil, fmt.Errorf("store: feedback %s: %w", id, ErrNotFound)
		}
		return nil, fmt.Errorf("store: read feedback %s: %w", id, err)
	}

	var feedback model.Feedback
	if err := json.Unmarshal(data, &feedback); err != nil {
		return nil, fmt.Errorf("store: parse feedback %s: %w", id, err)
	}
	return &feedback, nil
}

// SaveFeedback 写入一条实施反馈，整体覆盖。
func (fs *fileStore) SaveFeedback(feedback *model.Feedback) error {
	if err := feedback.Validate(); err != nil {
		return fmt.Errorf("store: %w", err)
	}
	if err := validFeedbackID(feedback.ID); err != nil {
		return err
	}

	fs.mu.Lock()
	defer fs.mu.Unlock()

	data, err := json.MarshalIndent(feedback, "", "  ")
	if err != nil {
		return fmt.Errorf("store: marshal feedback %s: %w", feedback.ID, err)
	}
	data = append(data, '\n')

	if err := os.MkdirAll(fs.feedbackDir(), 0o755); err != nil {
		return fmt.Errorf("store: mkdir feedback: %w", err)
	}
	target := fs.feedbackPath(feedback.ID)
	tmp := target + ".tmp"
	if err := os.WriteFile(tmp, data, 0o644); err != nil {
		return fmt.Errorf("store: write feedback %s: %w", feedback.ID, err)
	}
	if err := os.Rename(tmp, target); err != nil {
		return fmt.Errorf("store: rename feedback %s: %w", feedback.ID, err)
	}
	return nil
}

// ListFeedbacks 列出实施反馈，按提交时间倒序；solution 非空时只取该方案的。
func (fs *fileStore) ListFeedbacks(solution string) ([]*model.Feedback, error) {
	fs.mu.RLock()
	defer fs.mu.RUnlock()

	entries, err := os.ReadDir(fs.feedbackDir())
	if err != nil {
		if os.IsNotExist(err) {
			return nil, nil
		}
		return nil, fmt.Errorf("store: list feedback: %w", err)
	}

	feedbacks := make([]*model.Feedback, 0, len(entries))
	for _, e := range entries {
		if e.IsDir() || !strings.HasSuffix(e.Name(), ".json") {
			continue
		}
		data, err := os.ReadFile(filepath.Join(fs.feedbackDir(), e.Name()))
		if err != nil {
			return nil, fmt.Errorf("store: read feedback %s: %w", e.Name(), err)
		}
		var feedback model.Feedback
		if err := json.Unmarshal(data, &feedback); err != nil {
			return nil, fmt.Errorf("store: parse feedback %s: %w", e.Name(), err)
		}
		if solution != "" && feedback.Solution != solution {
			continue
		}
		feedbacks = append(feedbacks, &feedback)
	}
	sortBySubmittedAtDesc(feedbacks)
	return feedbacks, nil
}

// ---------- oss 驱动 ----------

func (s *ossStore) feedbackPrefix() string {
	return s.rootPrefix() + feedbackGroup + "/"
}

func (s *ossStore) feedbackKey(id string) string {
	return s.feedbackPrefix() + id + ".json"
}

// LoadFeedback 读取一条反馈对象；不存在时返回 ErrNotFound。
func (s *ossStore) LoadFeedback(id string) (*model.Feedback, error) {
	if err := validFeedbackID(id); err != nil {
		return nil, err
	}

	key := s.feedbackKey(id)
	exists, err := s.client.IsObjectExist(key)
	if err != nil {
		return nil, fmt.Errorf("store: 探测 %s: %w", key, err)
	}
	if !exists {
		return nil, fmt.Errorf("store: feedback %s: %w", id, ErrNotFound)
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

	var feedback model.Feedback
	if err := json.Unmarshal(data, &feedback); err != nil {
		return nil, fmt.Errorf("store: 解析 %s: %w", key, err)
	}
	return &feedback, nil
}

// SaveFeedback 写入一条反馈对象。
func (s *ossStore) SaveFeedback(feedback *model.Feedback) error {
	if err := feedback.Validate(); err != nil {
		return fmt.Errorf("store: %w", err)
	}
	if err := validFeedbackID(feedback.ID); err != nil {
		return err
	}

	data, err := json.MarshalIndent(feedback, "", "  ")
	if err != nil {
		return fmt.Errorf("store: 序列化 feedback %s: %w", feedback.ID, err)
	}
	if err := s.client.PutObject(s.feedbackKey(feedback.ID), append(data, '\n')); err != nil {
		return fmt.Errorf("store: 写入 feedback %s: %w", feedback.ID, err)
	}
	return nil
}

// ListFeedbacks 列出反馈分组下的全部对象；solution 非空时只取该方案的。
func (s *ossStore) ListFeedbacks(solution string) ([]*model.Feedback, error) {
	keys, err := s.client.ListKeys(s.feedbackPrefix())
	if err != nil {
		return nil, fmt.Errorf("store: 列反馈: %w", err)
	}

	prefix := s.feedbackPrefix()
	feedbacks := make([]*model.Feedback, 0, len(keys))
	for _, k := range keys {
		id := strings.TrimPrefix(k, prefix)
		if id == "" || strings.Contains(id, "/") || !strings.HasSuffix(id, ".json") {
			continue
		}
		feedback, err := s.LoadFeedback(strings.TrimSuffix(id, ".json"))
		if err != nil {
			return nil, err
		}
		if solution != "" && feedback.Solution != solution {
			continue
		}
		feedbacks = append(feedbacks, feedback)
	}
	sortBySubmittedAtDesc(feedbacks)
	return feedbacks, nil
}

// sortBySubmittedAtDesc 按提交时间倒序。SubmittedAt 是 RFC3339（UTC），字典序即时间序；
// 未盖章的记录排在最后，不让脏数据顶到最前。
func sortBySubmittedAtDesc(feedbacks []*model.Feedback) {
	sort.SliceStable(feedbacks, func(i, j int) bool {
		return feedbacks[i].SubmittedAt > feedbacks[j].SubmittedAt
	})
}
