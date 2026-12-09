package model

import (
	"encoding/json"
	"testing"
)

func TestTaskUnmarshalKeepsCustomFields(t *testing.T) {
	raw := `{"id":"c1","title":"标题","type":"research","category":"团队效能",
		"tags":{"source":"访谈","domain":"效能"},"startAt":"2026-05-01",
		"isSelected":true,"progress":0.5}`

	var task Task
	if err := json.Unmarshal([]byte(raw), &task); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	if task.ID != "c1" || task.Title != "标题" || task.Type != "research" {
		t.Fatalf("固定字段解析错：%+v", task)
	}
	if task.Tags["domain"] != "效能" {
		t.Fatalf("tags 解析错：%+v", task.Tags)
	}
	if task.StartAt == nil || *task.StartAt != "2026-05-01" {
		t.Fatalf("startAt 解析错：%v", task.StartAt)
	}
	if _, ok := task.Extra["isSelected"]; !ok {
		t.Fatalf("自定义字段丢失：%+v", task.Extra)
	}
	if _, ok := task.Extra["progress"]; !ok {
		t.Fatalf("自定义字段丢失：%+v", task.Extra)
	}
}

func TestTaskMarshalRoundTrip(t *testing.T) {
	raw := `{"id":"c1","title":"标题","description":"说明","type":"decide","category":"策略",
		"status":"confirmed","priority":"P2","assignee":"架构组","isSelected":true}`

	var task Task
	if err := json.Unmarshal([]byte(raw), &task); err != nil {
		t.Fatalf("unmarshal: %v", err)
	}
	out, err := json.Marshal(task)
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}

	var back map[string]any
	if err := json.Unmarshal(out, &back); err != nil {
		t.Fatalf("unmarshal output: %v", err)
	}
	for _, key := range []string{"id", "title", "description", "type", "category", "status", "priority", "assignee", "startAt", "endAt", "tags", "isSelected"} {
		if _, ok := back[key]; !ok {
			t.Fatalf("输出缺字段 %q：%s", key, out)
		}
	}
	if back["isSelected"] != true || back["priority"] != "P2" {
		t.Fatalf("自定义字段值丢失：%s", out)
	}
}

func TestTaskValidate(t *testing.T) {
	cases := []struct {
		name string
		task Task
		ok   bool
	}{
		{"缺 id", Task{Title: "x"}, false},
		{"缺 title", Task{ID: "x"}, false},
		{"齐全", Task{ID: "x", Title: "y"}, true},
	}
	for _, c := range cases {
		if err := c.task.Validate(); (err == nil) != c.ok {
			t.Fatalf("%s: 期望 ok=%v，实际 err=%v", c.name, c.ok, err)
		}
	}
}

func TestProjectTaskByIDAndRemove(t *testing.T) {
	project := Project{
		Name:  "project0",
		Title: "看板",
		Tasks: []Task{{ID: "a", Title: "甲"}, {ID: "b", Title: "乙"}},
	}
	if task, ok := project.TaskByID("b"); !ok || task.Title != "乙" {
		t.Fatalf("按 id 取卡片失败：%+v", task)
	}
	if !project.RemoveTask("a") {
		t.Fatalf("删除已有卡片失败")
	}
	if len(project.Tasks) != 1 || project.Tasks[0].ID != "b" {
		t.Fatalf("删除后剩余不对：%+v", project.Tasks)
	}
	if project.RemoveTask("zzz") {
		t.Fatalf("删除不存在的卡片应返回 false")
	}
}
