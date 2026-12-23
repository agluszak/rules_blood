package blood

import (
	"context"
	"sort"

	"github.com/bazel-contrib/bazel-gazelle/v2/config"
	"github.com/bazel-contrib/bazel-gazelle/v2/label"
	"github.com/bazel-contrib/bazel-gazelle/v2/resolve"
)

var builtinBloodDeps = map[string]label.Label{
	"bazel.runfiles": label.New("rules_blood", "blood/runfiles", "runfiles"),
}

func (*bloodLang) Imports(ctx context.Context, args resolve.ImportsArgs) (resolve.ImportsResult, error) {
	if err := ctx.Err(); err != nil {
		return resolve.ImportsResult{}, err
	}
	r := args.Rule
	if r.Kind() != "blood_library" && r.Kind() != "blood_package" {
		return resolve.ImportsResult{}, nil
	}
	pkgName := r.AttrString("package_name")
	if pkgName == "" {
		pkgName = r.Name()
	}
	return resolve.ImportsResult{
		Imports: []resolve.ImportSpec{
			{
				Lang: bloodName,
				Imp:  pkgName,
			},
		},
	}, nil
}

func (*bloodLang) Resolve(ctx context.Context, args resolve.ResolveArgs) error {
	if err := ctx.Err(); err != nil {
		return err
	}
	if args.Imports == nil {
		return nil
	}
	ti, ok := args.Imports.(targetImports)
	if !ok {
		return nil
	}

	candidates := dedupStrings(append(append([]string{}, ti.explicitDeps...), ti.candidateRefs...))
	if len(candidates) == 0 {
		return nil
	}

	depSet := map[string]bool{}
	libTarget := args.Rule.AttrString("lib")
	for _, imp := range candidates {
		if imp == ti.pkgName {
			continue
		}
		resolved, found, err := resolveBloodPackage(ctx, args.Config, args.Index, imp, args.From)
		if err != nil {
			return err
		}
		if !found {
			continue
		}
		if resolved == args.From {
			continue
		}
		rel := resolved.Rel(args.From.Repo, args.From.Pkg)
		relStr := rel.String()
		if libTarget != "" && relStr == libTarget {
			continue
		}
		depSet[relStr] = true
	}

	if len(depSet) == 0 {
		return nil
	}
	deps := make([]string, 0, len(depSet))
	for d := range depSet {
		deps = append(deps, d)
	}
	sort.Strings(deps)
	args.Rule.SetAttr("deps", deps)
	return nil
}

func resolveBloodPackage(
	ctx context.Context,
	c *config.Config,
	ix *resolve.RuleIndex,
	pkgName string,
	from label.Label,
) (label.Label, bool, error) {
	spec := resolve.ImportSpec{Lang: bloodName, Imp: pkgName}

	// 1. Explicit `# gazelle:resolve blood <pkg> <label>` override wins.
	if override, ok := resolve.FindRuleWithOverride(c, spec, bloodName); ok {
		return override, true, nil
	}

	// 2. Built-in rules_blood packages (such as `bazel.runfiles`).
	if builtin, ok := builtinBloodDeps[pkgName]; ok {
		return builtin, true, nil
	}

	// 3. Indexed workspace `blood_library` targets.
	matches, err := ix.Find(ctx, c, spec, bloodName)
	if err != nil {
		return label.NoLabel, false, err
	}
	for _, m := range matches {
		if m.Label != from {
			return m.Label, true, nil
		}
	}
	return label.NoLabel, false, nil
}
