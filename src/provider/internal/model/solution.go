package model

import "fmt"

// ValidateName 是 provider 侧的额外规矩：方案名不能与认领目录重名
// （认领记录住在 solution/claims/）。方案的字段与校验规则由标准库负责。
func ValidateName(name string) error {
	if name == claimsDirName {
		return fmt.Errorf("name %q 与认领目录冲突，换一个", claimsDirName)
	}
	return nil
}
