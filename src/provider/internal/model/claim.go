package model

import (
	"fmt"
	"time"
)

// Claim 是一个企业认领一个方案的记录。
//
// 认领人由身份云回填（Owner/Username），企业侧只填 Org 与三个接入产品——
// 同一份方案被不同企业认领时，各自的产品组合互不覆盖。
type Claim struct {
	// Solution 方案 name（契约里的 name），如 vibe-working / ai-coding。
	Solution string `json:"solution"`
	// Org 认领企业名。
	Org string `json:"org"`
	// Storage / Compute / Connector 本企业接入的三个产品。
	Storage   string `json:"storage"`
	Compute   string `json:"compute"`
	Connector string `json:"connector"`
	// Owner 认领人身份云 sub；Username 认领人显示名。
	Owner    string `json:"owner"`
	Username string `json:"username"`
	// CreatedAt 认领时间，RFC3339。
	CreatedAt string `json:"created_at"`
	// Marks 验收判定：验收标准 id → 当前结论。
	Marks map[string]Mark `json:"marks"`
	// History 判定留痕：每次判定追加一条，改判不覆盖。
	History []MarkEntry `json:"history,omitempty"`
}

// claimsDirName 是认领记录在方案分组下的目录名；方案 name 不能与它重名。
const claimsDirName = "claims"

// Mark 是一条验收标准的当前结论：谁在什么时候判的、结论是什么。
type Mark struct {
	Passed bool   `json:"passed"`
	By     string `json:"by"`
	At     string `json:"at"`
}

// MarkEntry 是一条判定留痕。改判不覆盖历史，一律追加——
// 企业自判与顾问复核是两个事实，都要留得下来。
type MarkEntry struct {
	Criterion string `json:"criterion"`
	Passed    bool   `json:"passed"`
	By        string `json:"by"`
	At        string `json:"at"`
}

// Validate 检查认领必需字段。
func (c Claim) Validate() error {
	if c.Solution == "" {
		return fmt.Errorf("solution is required")
	}
	return nil
}

// Stamp 给认领记录盖上认领人与时间。
func (c *Claim) Stamp(owner, username string, at time.Time) {
	c.Owner = owner
	c.Username = username
	c.CreatedAt = at.UTC().Format(time.RFC3339)
	if c.Marks == nil {
		c.Marks = map[string]Mark{}
	}
}

// MarkCriterion 记一条验收判定，判定人取身份云显示名。
func (c *Claim) MarkCriterion(criterion string, passed bool, by string, at time.Time) error {
	if criterion == "" {
		return fmt.Errorf("criterion is required")
	}
	if c.Marks == nil {
		c.Marks = map[string]Mark{}
	}
	stamp := at.UTC().Format(time.RFC3339)
	c.Marks[criterion] = Mark{Passed: passed, By: by, At: stamp}
	c.History = append(c.History, MarkEntry{Criterion: criterion, Passed: passed, By: by, At: stamp})
	return nil
}

// Passed 返回全部通过时为 true——验收结论只由记录算，不由页面算。
func (c Claim) Passed(total int) bool {
	if total <= 0 || len(c.Marks) < total {
		return false
	}
	for _, m := range c.Marks {
		if !m.Passed {
			return false
		}
	}
	return true
}
