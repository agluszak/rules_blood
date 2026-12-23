package blood

import (
	"github.com/bazel-contrib/bazel-gazelle/v2/config"
	"github.com/bazel-contrib/bazel-gazelle/v2/label"
	"github.com/bazel-contrib/bazel-gazelle/v2/language"
	"github.com/bazel-contrib/bazel-gazelle/v2/resolve"
	"github.com/bazel-contrib/bazel-gazelle/v2/rule"
)

type bloodLang struct{}

var (
	_ language.Language  = (*bloodLang)(nil)
	_ config.Configurer  = (*bloodLang)(nil)
	_ language.Generator = (*bloodLang)(nil)
	_ resolve.Indexer    = (*bloodLang)(nil)
	_ resolve.Resolver   = (*bloodLang)(nil)
)

// NewV2 returns the Gazelle v2 language extension for Blood (`rules_blood`).
func NewV2() language.Language {
	return &bloodLang{}
}

func (*bloodLang) Name() string {
	return bloodName
}

var bloodDefsLabel = label.New("rules_blood", "blood", "defs.bzl")

var bloodKinds = []rule.KindInfo{
	{
		Name:       "blood_library",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"srcs": true,
		},
		MergeableAttrs: map[string]bool{
			"srcs":        true,
			"c_srcs":      true,
			"c_hdrs":      true,
			"ffi_symbols": true,
		},
		ResolveAttrs: map[string]bool{
			"deps": true,
		},
	},
	{
		Name:       "blood_binary",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"srcs": true,
		},
		MergeableAttrs: map[string]bool{
			"srcs":        true,
			"c_srcs":      true,
			"c_hdrs":      true,
			"ffi_symbols": true,
		},
		ResolveAttrs: map[string]bool{
			"deps": true,
		},
	},
	{
		Name:       "blood_static_library",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"srcs": true,
		},
		MergeableAttrs: map[string]bool{
			"srcs":        true,
			"ffi_symbols": true,
		},
		ResolveAttrs: map[string]bool{
			"deps": true,
		},
	},
	{
		Name:       "blood_shared_library",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"srcs": true,
		},
		MergeableAttrs: map[string]bool{
			"srcs":        true,
			"ffi_symbols": true,
		},
		ResolveAttrs: map[string]bool{
			"deps": true,
		},
	},
	{
		Name:       "blood_test",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"srcs": true,
			"lib":  true,
		},
		MergeableAttrs: map[string]bool{
			"srcs": true,
		},
		ResolveAttrs: map[string]bool{
			"deps": true,
		},
	},
	{
		Name:       "blood_lint_test",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"target": true,
		},
		MergeableAttrs: map[string]bool{
			"target": true,
		},
	},
	{
		Name:       "blood_bench",
		LoadedFrom: bloodDefsLabel,
		MatchAny:   false,
		NonEmptyAttrs: map[string]bool{
			"srcs": true,
			"lib":  true,
		},
		MergeableAttrs: map[string]bool{
			"srcs": true,
		},
		ResolveAttrs: map[string]bool{
			"deps": true,
		},
	},
}

var bloodManagedKindSet = map[string]bool{
	"blood_library":        true,
	"blood_binary":         true,
	"blood_static_library": true,
	"blood_shared_library": true,
	"blood_test":           true,
	"blood_lint_test":      true,
	"blood_bench":          true,
}

func (*bloodLang) Kinds() []rule.KindInfo {
	return bloodKinds
}
