package model

// 实施反馈：方案落地之后，企业方回填的实际效果、成果文档与问题。
//
// 认领记的是「拿走了什么」，反馈记的是「做完之后变成了什么」——咨询系统存的
// 事实到这一层才闭环。一条反馈挂一个方案，提交人与提交时间由服务端盖章。

import (
	"crypto/rand"
	"encoding/hex"
	"fmt"
	"strings"
	"time"
)

// Feedback 是一条实施反馈。
type Feedback struct {
	// ID 反馈标识，服务端生成（时间前缀 + 随机后缀）。
	ID string `json:"id"`
	// Solution 关联方案的 name，与 Claim.Solution 同一标识。
	Solution string `json:"solution"`
	// Enterprise 企业名；同一方案被多家企业试用时，各自回填互不覆盖。
	Enterprise string `json:"enterprise"`
	// Effect 实际效果说明（正文，不看摘要的部分）。
	Effect string `json:"effect"`
	// Artifacts 成果文档链接，可多个。
	Artifacts []string `json:"artifacts"`
	// Issues 问题反馈。
	Issues string `json:"issues"`
	// SubmittedBy 提交人身份云 sub；SubmittedByName 提交人显示名。
	SubmittedBy     string `json:"submitted_by"`
	SubmittedByName string `json:"submitted_by_name"`
	// SubmittedAt 提交时间，RFC3339。
	SubmittedAt string `json:"submitted_at"`
}

// Validate 检查反馈必填字段：方案与效果必填，方案名不含路径分隔符。
func (f Feedback) Validate() error {
	if f.Solution == "" {
		return fmt.Errorf("solution is required")
	}
	if strings.ContainsAny(f.Solution, `/\`) || f.Solution == "." || f.Solution == ".." {
		return fmt.Errorf("invalid solution %q", f.Solution)
	}
	if f.Effect == "" {
		return fmt.Errorf("effect is required")
	}
	return nil
}

// Stamp 给反馈盖上提交人与时间；提交人取身份云，不取请求体。
func (f *Feedback) Stamp(sub, username string, at time.Time) {
	f.SubmittedBy = sub
	f.SubmittedByName = username
	f.SubmittedAt = at.UTC().Format(time.RFC3339)
	if f.Artifacts == nil {
		f.Artifacts = []string{}
	}
}

// NewFeedbackID 生成反馈标识：UTC 时间前缀 + 6 字节随机十六进制。
// 按字典序即按时间序，同一秒内提交多条也不撞。
func NewFeedbackID(at time.Time) string {
	stamp := at.UTC().Format("20060102T150405Z")
	var buf [6]byte
	if _, err := rand.Read(buf[:]); err != nil {
		// 随机源取不到时退回纳秒，宁可 id 可预测，也不要写不出记录
		return fmt.Sprintf("%s-%d", stamp, at.UTC().Nanosecond())
	}
	return stamp + "-" + hex.EncodeToString(buf[:])
}
