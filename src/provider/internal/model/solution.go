package model

import "fmt"

// Solution 是一个标准化交付单元的契约：标题、一句话描述与 markdown 正文。
//
// 契约住在 provider 的桶里（<prefix>/solution/<name>.json），Lite 与 Site 每次读——
// 改正文 = 传 OSS，不发版。正文固定四段：需求、意图、方案、验收；
// 验收标准是正文中的任务列表条目（- [ ] 标准原文），判定记录按原文落 key。
type Solution struct {
	Name        string `json:"name"`
	Title       string `json:"title"`
	Description string `json:"description"`
	Content     string `json:"content"`
}

// Validate 检查方案契约必需字段。
func (s Solution) Validate() error {
	if s.Name == "" {
		return fmt.Errorf("name is required")
	}
	if s.Name == claimsDirName {
		return fmt.Errorf("name %q 与认领目录冲突，换一个", claimsDirName)
	}
	if s.Title == "" {
		return fmt.Errorf("title is required")
	}
	if s.Content == "" {
		return fmt.Errorf("content is required")
	}
	return nil
}
