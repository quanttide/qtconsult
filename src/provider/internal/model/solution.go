package model

import "fmt"

// SolutionCriterion 是一条验收标准；id 稳定，判定记录按它落 key。
type SolutionCriterion struct {
	ID       string `json:"id"`
	Standard string `json:"standard"`
}

// SolutionSlots 是方案的三个槽位名。方案固定槽位，具体产品由企业填。
type SolutionSlots struct {
	Storage   string `json:"storage"`
	Compute   string `json:"compute"`
	Connector string `json:"connector"`
}

// Solution 是一个标准化交付单元的契约：目标、步骤、验收标准。
//
// 契约住在 provider 的桶里（<prefix>/solution/<slug>.json），Lite 每次读——
// 改标准 = 传 OSS，不发版。方案主体不含产品名，产品只出现在认领记录上。
type Solution struct {
	Slug       string              `json:"slug"`
	Name       string              `json:"name"`
	Summary    string              `json:"summary"`
	Problem    string              `json:"problem"`
	Conclusion string              `json:"conclusion"`
	Slots      SolutionSlots       `json:"slots"`
	Goal       string              `json:"goal"`
	Steps      []string            `json:"steps"`
	Acceptance []SolutionCriterion `json:"acceptance"`
	Source     string              `json:"source,omitempty"`
}

// Validate 检查方案契约必需字段。
func (s Solution) Validate() error {
	if s.Slug == "" {
		return fmt.Errorf("slug is required")
	}
	if s.Slug == claimsDirName {
		return fmt.Errorf("slug %q 与认领目录冲突，换一个", claimsDirName)
	}
	if s.Name == "" {
		return fmt.Errorf("name is required")
	}
	if s.Goal == "" {
		return fmt.Errorf("goal is required")
	}
	if len(s.Acceptance) == 0 {
		return fmt.Errorf("acceptance is required")
	}
	for _, c := range s.Acceptance {
		if c.ID == "" || c.Standard == "" {
			return fmt.Errorf("acceptance criteria need id and standard")
		}
	}
	return nil
}
