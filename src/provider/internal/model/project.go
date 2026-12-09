// Package model 承载 qtconsult 看板的数据模型：工作区、项目、任务卡。
//
// 一张任务卡就是看板上的一个作业事实，用 type 标明所属阶段（clarify / research /
// decide / execute）。各阶段的业务字段不同，所以除固定字段外的键原样收在 Extra 里，
// 读写往返不丢字段。
package model

import (
	"encoding/json"
	"fmt"
)

// TaskTypes 是四个阶段的任务类型，顺序即 OODA 循环。
var TaskTypes = []string{"clarify", "research", "decide", "execute"}

// Task 是看板上的一张任务卡。
type Task struct {
	// ID 卡片标识，工作区内唯一。
	ID string
	// Title 卡片标题，一句话概括这个作业事实。
	Title string
	// Description 展开说明。
	Description string
	// Type 所属阶段：clarify / research / decide / execute。
	Type string
	// Category 业务分类，如「战略」「团队效能」。
	Category string
	// Status 状态，如 pending / confirmed / in_progress / done / blocked。
	Status *string
	// Tags 标签，键值对（如 source / domain / upstream）。
	Tags map[string]string
	// Priority 优先级，如 P1 / P2。
	Priority *string
	// Assignee 负责人。
	Assignee *string
	// StartAt 起始时间，ISO 日期字符串。
	StartAt *string
	// EndAt 结束时间，ISO 日期字符串。
	EndAt *string
	// Extra 未识别的字段，原样保留。
	Extra map[string]json.RawMessage
}

// taskFields 是 Task 的固定字段名，用于区分固定字段与自定义字段。
var taskFields = map[string]bool{
	"id": true, "title": true, "description": true, "type": true, "category": true,
	"status": true, "tags": true, "priority": true, "assignee": true,
	"startAt": true, "endAt": true,
}

// MarshalJSON 输出固定字段 + 自定义字段。固定字段始终输出（缺省为空或 null），
// 与迁移前的响应形状保持一致。
func (t Task) MarshalJSON() ([]byte, error) {
	m := make(map[string]json.RawMessage, len(t.Extra)+len(taskFields))
	m["id"] = mustMarshal(t.ID)
	m["title"] = mustMarshal(t.Title)
	m["description"] = mustMarshal(t.Description)
	m["type"] = mustMarshal(t.Type)
	m["category"] = mustMarshal(t.Category)
	m["status"] = marshalPtr(t.Status)
	m["priority"] = marshalPtr(t.Priority)
	m["assignee"] = marshalPtr(t.Assignee)
	m["startAt"] = marshalPtr(t.StartAt)
	m["endAt"] = marshalPtr(t.EndAt)
	if t.Tags == nil {
		m["tags"] = mustMarshal(map[string]string{})
	} else {
		m["tags"] = mustMarshal(t.Tags)
	}
	for k, v := range t.Extra {
		if taskFields[k] {
			continue
		}
		m[k] = v
	}
	return json.Marshal(m)
}

// UnmarshalJSON 读取固定字段，其余键收进 Extra。
func (t *Task) UnmarshalJSON(data []byte) error {
	var raw map[string]json.RawMessage
	if err := json.Unmarshal(data, &raw); err != nil {
		return err
	}

	var out Task
	for k, v := range raw {
		var err error
		switch k {
		case "id":
			err = json.Unmarshal(v, &out.ID)
		case "title":
			err = json.Unmarshal(v, &out.Title)
		case "description":
			err = json.Unmarshal(v, &out.Description)
		case "type":
			err = json.Unmarshal(v, &out.Type)
		case "category":
			err = json.Unmarshal(v, &out.Category)
		case "status":
			err = json.Unmarshal(v, &out.Status)
		case "priority":
			err = json.Unmarshal(v, &out.Priority)
		case "assignee":
			err = json.Unmarshal(v, &out.Assignee)
		case "startAt":
			err = json.Unmarshal(v, &out.StartAt)
		case "endAt":
			err = json.Unmarshal(v, &out.EndAt)
		case "tags":
			err = json.Unmarshal(v, &out.Tags)
		default:
			if out.Extra == nil {
				out.Extra = make(map[string]json.RawMessage, len(raw))
			}
			out.Extra[k] = v
		}
		if err != nil {
			return fmt.Errorf("card field %q: %w", k, err)
		}
	}
	*t = out
	return nil
}

// Validate 检查建卡必需字段：id 与 title 都不能为空。
func (t Task) Validate() error {
	if t.ID == "" {
		return fmt.Errorf("id is required")
	}
	if t.Title == "" {
		return fmt.Errorf("title is required")
	}
	return nil
}

// Project 是一个咨询项目的看板。
type Project struct {
	// ID 项目标识。
	ID string `json:"id"`
	// Name 项目名（工作区内唯一，作存储键）。
	Name string `json:"name"`
	// Title 项目标题。
	Title string `json:"title"`
	// WorkspaceID 所属工作区；读入时若缺失按目录名补齐。
	WorkspaceID string `json:"workspace_id,omitempty"`
	// Tasks 全量任务卡，阶段由卡上的 type 决定。
	Tasks []Task `json:"tasks"`
}

// TaskByID 返回指定 id 的任务卡。
func (p *Project) TaskByID(id string) (*Task, bool) {
	for i := range p.Tasks {
		if p.Tasks[i].ID == id {
			return &p.Tasks[i], true
		}
	}
	return nil, false
}

// RemoveTask 删除指定 id 的任务卡，返回是否删到。
func (p *Project) RemoveTask(id string) bool {
	for i := range p.Tasks {
		if p.Tasks[i].ID == id {
			p.Tasks = append(p.Tasks[:i], p.Tasks[i+1:]...)
			return true
		}
	}
	return false
}

// Workspace 是一个工作区：一个客户一个工作区，内含若干项目。
type Workspace struct {
	// ID 工作区标识。
	ID string `json:"id"`
	// Name 工作区显示名，取目录名。
	Name string `json:"name"`
	// ProjectIDs 工作区内的项目 id 列表。
	ProjectIDs []string `json:"project_ids"`
}

func mustMarshal(v any) json.RawMessage {
	data, err := json.Marshal(v)
	if err != nil {
		// 固定字段都是可序列化的基础类型，走到这里说明类型定义写错了。
		panic(fmt.Sprintf("model: marshal: %v", err))
	}
	return data
}

func marshalPtr[T any](p *T) json.RawMessage {
	if p == nil {
		return json.RawMessage("null")
	}
	return mustMarshal(*p)
}
