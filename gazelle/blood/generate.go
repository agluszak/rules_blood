package blood

import (
	"context"
	"path"
	"path/filepath"
	"sort"
	"strings"

	"github.com/bazel-contrib/bazel-gazelle/v2/language"
	"github.com/bazel-contrib/bazel-gazelle/v2/rule"
)

// targetImports holds unresolved Blood package references attached as rule private imports.
type targetImports struct {
	pkgName       string
	explicitDeps  []string
	candidateRefs []string
}

func sanitizeTargetName(name string) string {
	s := strings.ReplaceAll(name, ".", "_")
	s = strings.ReplaceAll(s, "-", "_")
	if s == "" {
		return "blood_pkg"
	}
	return s
}

func dedupStrings(in []string) []string {
	if len(in) == 0 {
		return nil
	}
	seen := make(map[string]bool, len(in))
	out := make([]string, 0, len(in))
	for _, s := range in {
		if s == "" || seen[s] {
			continue
		}
		seen[s] = true
		out = append(out, s)
	}
	sort.Strings(out)
	return out
}

func (*bloodLang) Generate(ctx context.Context, args language.GenerateArgs) (language.GenerateResult, error) {
	if err := ctx.Err(); err != nil {
		return language.GenerateResult{}, err
	}
	bc := getBloodConfig(args.Config)
	if !bc.enabled {
		return language.GenerateResult{}, nil
	}

	var manifest ManifestInfo
	if content, ok := readFileIfExists(filepath.Join(args.Dir, "package.blood")); ok {
		manifest = ParsePackageManifest(content)
	}

	var bloodFiles []FileInfo
	for _, fname := range args.RegularFiles {
		if !strings.HasSuffix(fname, ".blood") || fname == "package.blood" || fname == "workspace.blood" {
			continue
		}
		content, ok := readFileIfExists(filepath.Join(args.Dir, fname))
		if !ok {
			continue
		}
		bloodFiles = append(bloodFiles, ParseBloodSource(fname, content))
	}

	// If package.blood specifies `src: "src"` (or similar) and that subdirectory has no BUILD file,
	// collect `.blood` sources from inside it.
	if manifest.Present && manifest.SrcRoot != "" {
		srcDir := filepath.Join(args.Dir, filepath.FromSlash(manifest.SrcRoot))
		entries, err := filepath.Glob(filepath.Join(srcDir, "*.blood"))
		if err == nil {
			sort.Strings(entries)
			for _, full := range entries {
				rel := path.Join(manifest.SrcRoot, filepath.Base(full))
				content, ok := readFileIfExists(full)
				if !ok {
					continue
				}
				bloodFiles = append(bloodFiles, ParseBloodSource(rel, content))
			}
		}
	}

	if len(bloodFiles) == 0 {
		return language.GenerateResult{
			Empty: staleEmptyRules(args.File, nil),
		}, nil
	}

	sort.Slice(bloodFiles, func(i, j int) bool {
		return bloodFiles[i].RelPath < bloodFiles[j].RelPath
	})

	var mainSrcs, testOnlySrcs, benchOnlySrcs []string
	var mainRefs, testRefs, benchRefs []string
	var exportSyms []string
	hasMain := false
	hasInlineTests := false
	hasBenchInMain := false
	inferredNS := ""

	for _, fi := range bloodFiles {
		if inferredNS == "" && fi.Namespace != "" {
			inferredNS = fi.Namespace
		}
		exportSyms = append(exportSyms, fi.ExportSyms...)
		if isTestSourceName(fi.RelPath) {
			testOnlySrcs = append(testOnlySrcs, fi.RelPath)
			testRefs = append(testRefs, fi.RefPrefixes...)
			continue
		}
		if isBenchSourceName(fi.RelPath) {
			benchOnlySrcs = append(benchOnlySrcs, fi.RelPath)
			benchRefs = append(benchRefs, fi.RefPrefixes...)
			continue
		}
		mainSrcs = append(mainSrcs, fi.RelPath)
		mainRefs = append(mainRefs, fi.RefPrefixes...)
		if fi.HasMain {
			hasMain = true
		}
		if fi.HasTests {
			hasInlineTests = true
		}
		if fi.HasBench {
			hasBenchInMain = true
		}
	}

	pkgName := manifest.Name
	if pkgName == "" {
		pkgName = inferredNS
	}
	if pkgName == "" {
		if args.Rel == "" {
			pkgName = "root"
		} else {
			pkgName = path.Base(args.Rel)
		}
	}
	targetBase := sanitizeTargetName(pkgName)
	exportSyms = dedupStrings(append(exportSyms, manifest.FFISymbols...))

	var gen []*rule.Rule
	var imports []any
	generatedNames := map[string]bool{}

	primaryKind := "blood_library"
	if hasMain {
		primaryKind = "blood_binary"
	}

	if len(mainSrcs) > 0 {
		r := rule.NewRule(primaryKind, targetBase)
		r.SetAttr("srcs", mainSrcs)
		if pkgName != targetBase {
			r.SetAttr("package_name", pkgName)
		}
		if manifest.SrcRoot != "" {
			r.SetAttr("src_root", manifest.SrcRoot)
		}
		if manifest.Entry != "" && primaryKind == "blood_binary" {
			r.SetAttr("entry", manifest.Entry)
		}
		if manifest.HasCaps {
			r.SetAttr("caps", manifest.Caps)
		}
		if len(exportSyms) > 0 {
			r.SetAttr("ffi_symbols", exportSyms)
		}
		if len(manifest.CSources) > 0 {
			r.SetAttr("c_srcs", manifest.CSources)
		}
		if bc.visibility != "" {
			r.SetAttr("visibility", []string{bc.visibility})
		} else if primaryKind == "blood_library" {
			r.SetAttr("visibility", []string{"//visibility:public"})
		}

		gen = append(gen, r)
		imports = append(imports, targetImports{
			pkgName:       pkgName,
			explicitDeps:  manifest.Deps,
			candidateRefs: dedupStrings(mainRefs),
		})
		generatedNames[targetBase] = true

		if bc.emitLint {
			lintName := targetBase + "_lint_test"
			lr := rule.NewRule("blood_lint_test", lintName)
			lr.SetAttr("size", "small")
			lr.SetAttr("target", ":"+targetBase)
			gen = append(gen, lr)
			imports = append(imports, nil)
			generatedNames[lintName] = true
		}
	}

	if len(testOnlySrcs) > 0 || hasInlineTests {
		testName := targetBase + "_test"
		tr := rule.NewRule("blood_test", testName)
		tr.SetAttr("size", bc.testSize)
		if primaryKind == "blood_library" && len(mainSrcs) > 0 {
			tr.SetAttr("lib", ":"+targetBase)
			if len(testOnlySrcs) > 0 {
				tr.SetAttr("srcs", testOnlySrcs)
			}
		} else {
			combined := append(append([]string{}, mainSrcs...), testOnlySrcs...)
			sort.Strings(combined)
			tr.SetAttr("srcs", combined)
			tr.SetAttr("package_name", pkgName)
			if manifest.SrcRoot != "" {
				tr.SetAttr("src_root", manifest.SrcRoot)
			}
			if len(exportSyms) > 0 {
				tr.SetAttr("ffi_symbols", exportSyms)
			}
			if len(manifest.CSources) > 0 {
				tr.SetAttr("c_srcs", manifest.CSources)
			}
		}
		allTestRefs := dedupStrings(append(append([]string{}, mainRefs...), testRefs...))
		gen = append(gen, tr)
		imports = append(imports, targetImports{
			pkgName:       pkgName,
			explicitDeps:  manifest.Deps,
			candidateRefs: allTestRefs,
		})
		generatedNames[testName] = true
	}

	if len(benchOnlySrcs) > 0 || hasBenchInMain {
		benchName := targetBase + "_bench"
		br := rule.NewRule("blood_bench", benchName)
		if primaryKind == "blood_library" && len(mainSrcs) > 0 {
			br.SetAttr("lib", ":"+targetBase)
			if len(benchOnlySrcs) > 0 {
				br.SetAttr("srcs", benchOnlySrcs)
			}
		} else {
			combined := append(append([]string{}, mainSrcs...), benchOnlySrcs...)
			sort.Strings(combined)
			br.SetAttr("srcs", combined)
			br.SetAttr("package_name", pkgName)
		}
		allBenchRefs := dedupStrings(append(append([]string{}, mainRefs...), benchRefs...))
		gen = append(gen, br)
		imports = append(imports, targetImports{
			pkgName:       pkgName,
			explicitDeps:  manifest.Deps,
			candidateRefs: allBenchRefs,
		})
		generatedNames[benchName] = true
	}

	// Support Gazelle v2 lazy indexing: map referenced Blood package names under any
	// configured `# gazelle:blood_search <dir>` prefixes to candidate directories to index.
	var relsToIndex []string
	if len(bc.searchDirs) > 0 {
		allRefs := dedupStrings(append(append(append(append([]string{}, manifest.Deps...), mainRefs...), testRefs...), benchRefs...))
		for _, searchDir := range bc.searchDirs {
			for _, ref := range allRefs {
				if ref == pkgName {
					continue
				}
				relPath := strings.ReplaceAll(ref, ".", "/")
				if searchDir != "" {
					relPath = path.Join(searchDir, relPath)
				}
				relsToIndex = append(relsToIndex, relPath)
			}
		}
		relsToIndex = dedupStrings(relsToIndex)
	}

	return language.GenerateResult{
		Gen:         gen,
		Empty:       staleEmptyRules(args.File, generatedNames),
		Imports:     imports,
		RelsToIndex: relsToIndex,
	}, nil
}

func staleEmptyRules(f *rule.File, keep map[string]bool) []*rule.Rule {
	if f == nil {
		return nil
	}
	var empty []*rule.Rule
	for _, r := range f.Rules {
		if !bloodManagedKindSet[r.Kind()] {
			continue
		}
		if keep != nil && keep[r.Name()] {
			continue
		}
		empty = append(empty, rule.NewRule(r.Kind(), r.Name()))
	}
	return empty
}
