package store

import (
	"errors"
	"testing"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

func sampleProject(name string) *model.Project {
	status := "pending"
	return &model.Project{
		ID:    "id-" + name,
		Name:  name,
		Title: "项目 " + name,
		Tasks: []model.Task{{ID: "t1", Title: "卡片一", Type: "clarify", Status: &status}},
	}
}

func TestNewDispatchesDriver(t *testing.T) {
	for _, driver := range []string{"", "file", "local", "FILE"} {
		st, err := New(Config{Driver: driver, Path: t.TempDir()})
		if err != nil {
			t.Fatalf("driver %q: %v", driver, err)
		}
		if _, ok := st.(*fileStore); !ok {
			t.Fatalf("driver %q 未落到本地文件实现：%T", driver, st)
		}
	}

	if _, err := New(Config{Driver: "redis"}); err == nil {
		t.Fatalf("未知驱动应当报错")
	}
}

func TestFileStoreSaveLoad(t *testing.T) {
	st, err := New(Config{Path: t.TempDir()})
	if err != nil {
		t.Fatalf("new store: %v", err)
	}

	if err := st.Save("workspace1", "project1", sampleProject("project1")); err != nil {
		t.Fatalf("save: %v", err)
	}

	project, err := st.Load("workspace1", "project1")
	if err != nil {
		t.Fatalf("load: %v", err)
	}
	if project.Name != "project1" || project.WorkspaceID != "workspace1" {
		t.Fatalf("读回内容不对：%+v", project)
	}
	if len(project.Tasks) != 1 || project.Tasks[0].Status == nil || *project.Tasks[0].Status != "pending" {
		t.Fatalf("读回卡片不对：%+v", project.Tasks)
	}
}

func TestFileStoreNotFound(t *testing.T) {
	st, _ := New(Config{Path: t.TempDir()})

	_, err := st.Load("workspace1", "missing")
	if !errors.Is(err, ErrNotFound) {
		t.Fatalf("缺失对象应返回 ErrNotFound，实际 %v", err)
	}
	if !IsNotFound(err) {
		t.Fatalf("IsNotFound 判定失败")
	}
}

func TestFileStoreList(t *testing.T) {
	st, _ := New(Config{Path: t.TempDir()})

	if err := st.Save("workspace0", "project0", sampleProject("project0")); err != nil {
		t.Fatalf("save: %v", err)
	}
	if err := st.Save("workspace1", "project1", sampleProject("project1")); err != nil {
		t.Fatalf("save: %v", err)
	}

	workspaces, err := st.ListWorkspaces()
	if err != nil {
		t.Fatalf("list workspaces: %v", err)
	}
	if len(workspaces) != 2 || workspaces[0] != "workspace0" || workspaces[1] != "workspace1" {
		t.Fatalf("工作区列表不对：%v", workspaces)
	}

	projects, err := st.ListProjects("workspace0")
	if err != nil {
		t.Fatalf("list projects: %v", err)
	}
	if len(projects) != 1 || projects[0] != "project0" {
		t.Fatalf("项目列表不对：%v", projects)
	}

	if empty, err := st.ListProjects("nope"); err != nil || len(empty) != 0 {
		t.Fatalf("不存在的工作区应返回空列表，实际 %v %v", empty, err)
	}
}
