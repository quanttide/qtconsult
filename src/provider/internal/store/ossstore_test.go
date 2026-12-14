package store

import (
	"bytes"
	"encoding/json"
	"errors"
	"io"
	"sort"
	"strings"
	"testing"

	"github.com/quanttide/qtconsult-provider/internal/model"
)

// fakeBucket 是 objectStore 的内存实现，键按 "/" 分组成「目录」。
type fakeBucket struct {
	objects map[string][]byte
}

func newFakeBucket() *fakeBucket {
	return &fakeBucket{objects: make(map[string][]byte)}
}

func (f *fakeBucket) IsObjectExist(key string) (bool, error) {
	_, ok := f.objects[key]
	return ok, nil
}

func (f *fakeBucket) GetObject(key string) (io.ReadCloser, error) {
	data, ok := f.objects[key]
	if !ok {
		return nil, errors.New("NoSuchKey")
	}
	return io.NopCloser(bytes.NewReader(data)), nil
}

func (f *fakeBucket) PutObject(key string, data []byte) error {
	f.objects[key] = data
	return nil
}

func (f *fakeBucket) DeleteObject(key string) error {
	delete(f.objects, key)
	return nil
}

func (f *fakeBucket) ListCommonPrefixes(prefix string) ([]string, error) {
	seen := make(map[string]bool)
	for key := range f.objects {
		rest, ok := strings.CutPrefix(key, prefix)
		if !ok {
			continue
		}
		dir, _, found := strings.Cut(rest, "/")
		if !found || dir == "" {
			continue
		}
		seen[prefix+dir+"/"] = true
	}
	out := make([]string, 0, len(seen))
	for p := range seen {
		out = append(out, p)
	}
	sort.Strings(out)
	return out, nil
}

func (f *fakeBucket) ListKeys(prefix string) ([]string, error) {
	out := make([]string, 0, len(f.objects))
	for key := range f.objects {
		if strings.HasPrefix(key, prefix) {
			out = append(out, key)
		}
	}
	sort.Strings(out)
	return out, nil
}

func TestOSSKeyLayout(t *testing.T) {
	cases := []struct {
		prefix string
		want   string
	}{
		{"", "board/workspace1/project1.json"},
		{"platform", "platform/board/workspace1/project1.json"},
		{"/platform/", "platform/board/workspace1/project1.json"},
	}
	for _, c := range cases {
		s := newOSSStoreWith(c.prefix, newFakeBucket())
		if got := s.key("workspace1", "project1"); got != c.want {
			t.Fatalf("prefix %q: 键 %q，期望 %q", c.prefix, got, c.want)
		}
	}
}

func TestOSSSaveLoad(t *testing.T) {
	bucket := newFakeBucket()
	st := newOSSStoreWith("platform", bucket)

	if err := st.Save("workspace1", "project1", sampleProject("project1")); err != nil {
		t.Fatalf("save: %v", err)
	}
	if _, ok := bucket.objects["platform/board/workspace1/project1.json"]; !ok {
		t.Fatalf("对象键未按 prefix/board/workspace/project.json 落地：%v", bucket.objects)
	}

	project, err := st.Load("workspace1", "project1")
	if err != nil {
		t.Fatalf("load: %v", err)
	}
	if project.Name != "project1" || project.WorkspaceID != "workspace1" {
		t.Fatalf("读回内容不对：%+v", project)
	}
}

func TestOSSLoadMissingMapsToNotFound(t *testing.T) {
	st := newOSSStoreWith("platform", newFakeBucket())

	_, err := st.Load("workspace1", "missing")
	if !errors.Is(err, ErrNotFound) {
		t.Fatalf("缺失对象应返回 ErrNotFound，实际 %v", err)
	}
}

func TestOSSList(t *testing.T) {
	bucket := newFakeBucket()
	st := newOSSStoreWith("platform", bucket)

	for _, name := range []string{"workspace0/project0", "workspace1/project1"} {
		workspace, project, _ := strings.Cut(name, "/")
		if err := st.Save(workspace, project, sampleProject(project)); err != nil {
			t.Fatalf("save: %v", err)
		}
	}
	// 前缀外、以及分组外的老键都不参与列举
	bucket.objects["other/board/workspace9/project9.json"] = []byte(`{}`)
	bucket.objects["platform/workspace9/project9.json"] = []byte(`{}`)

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
}

func TestOSSSaveProducesParseableProject(t *testing.T) {
	bucket := newFakeBucket()
	st := newOSSStoreWith("", bucket)

	if err := st.Save("workspace1", "project1", sampleProject("project1")); err != nil {
		t.Fatalf("save: %v", err)
	}

	var project map[string]any
	raw := bucket.objects["board/workspace1/project1.json"]
	if err := json.Unmarshal(raw, &project); err != nil {
		t.Fatalf("写入内容不是合法 JSON：%v", err)
	}
	if project["name"] != "project1" {
		t.Fatalf("写入内容不对：%s", raw)
	}
}

func TestOSSReadsLegacyKeyButWritesGrouped(t *testing.T) {
	bucket := newFakeBucket()
	st := newOSSStoreWith("platform", bucket)

	// 分组成型前的老对象：键里没有 board/
	legacy, err := json.Marshal(sampleProject("project1"))
	if err != nil {
		t.Fatalf("marshal: %v", err)
	}
	bucket.objects["platform/workspace1/project1.json"] = legacy

	project, err := st.Load("workspace1", "project1")
	if err != nil {
		t.Fatalf("老键应仍可读：%v", err)
	}
	if project.Name != "project1" {
		t.Fatalf("读回内容不对：%+v", project)
	}

	if err := st.Save("workspace1", "project1", project); err != nil {
		t.Fatalf("save: %v", err)
	}
	if _, ok := bucket.objects["platform/board/workspace1/project1.json"]; !ok {
		t.Fatalf("写入应落到分组后的新键：%v", bucket.objects)
	}
}

func TestOSSClaimKeyLayout(t *testing.T) {
	bucket := newFakeBucket()
	st := newOSSStoreWith("platform", bucket)
	claim := &model.Claim{
		Solution:  "vibe-working",
		Owner:     "sub-1",
		Username:  "顾问甲",
		CreatedAt: "2026-12-09T00:00:00Z",
		Marks:     map[string]model.Mark{},
	}
	if err := st.SaveClaim(claim); err != nil {
		t.Fatalf("save claim: %v", err)
	}
	if _, ok := bucket.objects["platform/solution/claims/sub-1/vibe-working.json"]; !ok {
		t.Fatalf("认领对象键未按 solution/claims/<owner>/<solution>.json 落地：%v", bucket.objects)
	}

	rows, err := st.ListClaims("sub-1")
	if err != nil {
		t.Fatalf("list claims: %v", err)
	}
	if len(rows) != 1 || rows[0].Solution != "vibe-working" {
		t.Fatalf("认领列表不对：%+v", rows)
	}
}
