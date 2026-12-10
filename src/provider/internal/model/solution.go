package model

import (
	"fmt"

	quanttide "github.com/quanttide/quanttide-tech-toolkit/packages/go/pkg"
)

// Solution 是咨询解决方案契约，形状固化在 quanttide-tech-toolkit 的 ConsultSolution：
// name / title / description / content（markdown 四段：需求、意图、方案、验收）。
//
// provider 只多一条自己的规矩：方案名不能与认领目录重名（认领记录住 solution/claims/）。
type Solution = quanttide.ConsultSolution

// ValidateSolution 是 provider 侧的契约校验：工具包的三条必填 +
// 「方案名不能与认领目录重名」。
func ValidateSolution(solution *Solution) error {
	if err := solution.Validate(); err != nil {
		return err
	}
	if solution.Name == claimsDirName {
		return fmt.Errorf("name %q 与认领目录冲突，换一个", claimsDirName)
	}
	return nil
}
