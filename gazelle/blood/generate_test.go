package blood

import (
	"context"
	"os"
	"path/filepath"
	"reflect"
	"testing"

	"github.com/bazel-contrib/bazel-gazelle/v2/config"
	"github.com/bazel-contrib/bazel-gazelle/v2/label"
	"github.com/bazel-contrib/bazel-gazelle/v2/language"
	"github.com/bazel-contrib/bazel-gazelle/v2/resolve"
	"github.com/bazel-contrib/bazel-gazelle/v2/rule"
)

func TestGenerateAndResolveMultiPackage(t *testing.T) {
	ctx := context.Background()
	tmp := t.TempDir()
	mathDir := filepath.Join(tmp, "math")
	appDir := filepath.Join(tmp, "app")
	if err := os.MkdirAll(mathDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.MkdirAll(appDir, 0o755); err != nil {
		t.Fatal(err)
	}

	if err := os.WriteFile(filepath.Join(mathDir, "math.blood"), []byte("namespace math\npub fn add(a: i64, b: i64) -> i64 { a + b }\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(mathDir, "math_tests.blood"), []byte("namespace math\ntest \"add\" { assert add(1, 2) == 3 }\n"), 0o644); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(appDir, "main.blood"), []byte("namespace app\npub fn main() { let _ = math.add(1, 2) }\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	lang := NewV2().(*bloodLang)
	c := config.New()
	c.RepoRoot = tmp
	resCfg := &resolve.Configurer{}
	if err := resCfg.Configure(ctx, config.ConfigureArgs{Config: c}); err != nil {
		t.Fatal(err)
	}
	if err := lang.Configure(ctx, config.ConfigureArgs{Config: c}); err != nil {
		t.Fatal(err)
	}

	mathRes, err := lang.Generate(ctx, language.GenerateArgs{
		Config:       c,
		Dir:          mathDir,
		Rel:          "math",
		RegularFiles: []string{"math.blood", "math_tests.blood"},
	})
	if err != nil {
		t.Fatal(err)
	}
	if len(mathRes.Gen) != 3 {
		t.Fatalf("expected 3 rules for math (library, lint_test, test), got %d", len(mathRes.Gen))
	}
	if mathRes.Gen[0].Kind() != "blood_library" || mathRes.Gen[0].Name() != "math" {
		t.Fatalf("unexpected primary math rule: %s %s", mathRes.Gen[0].Kind(), mathRes.Gen[0].Name())
	}
	if mathRes.Gen[1].Kind() != "blood_lint_test" || mathRes.Gen[2].Kind() != "blood_test" {
		t.Fatalf("unexpected companion math rules: %s, %s", mathRes.Gen[1].Kind(), mathRes.Gen[2].Kind())
	}

	appRes, err := lang.Generate(ctx, language.GenerateArgs{
		Config:       c,
		Dir:          appDir,
		Rel:          "app",
		RegularFiles: []string{"main.blood"},
	})
	if err != nil {
		t.Fatal(err)
	}
	if len(appRes.Gen) != 2 {
		t.Fatalf("expected 2 rules for app (binary, lint_test), got %d", len(appRes.Gen))
	}
	if appRes.Gen[0].Kind() != "blood_binary" || appRes.Gen[0].Name() != "app" {
		t.Fatalf("unexpected app rule: %s %s", appRes.Gen[0].Kind(), appRes.Gen[0].Name())
	}

	// Index math rules and resolve app deps using Gazelle v2 RuleIndex.
	ix := resolve.NewRuleIndex(func(r *rule.Rule, pkgRel string) resolve.Indexer {
		return lang
	}, nil, nil)
	mathFile := rule.EmptyFile(filepath.Join(mathDir, "BUILD.bazel"), "math")
	for _, r := range mathRes.Gen {
		r.Insert(mathFile)
	}
	if err := ix.AddRule(ctx, c, mathRes.Gen[0], mathFile); err != nil {
		t.Fatal(err)
	}
	ix.Finish()

	if err := lang.Resolve(ctx, resolve.ResolveArgs{
		Config:  c,
		Index:   ix,
		Rule:    appRes.Gen[0],
		Imports: appRes.Imports[0],
		From:    label.New("", "app", "app"),
	}); err != nil {
		t.Fatal(err)
	}
	deps := appRes.Gen[0].AttrStrings("deps")
	wantDeps := []string{"//math"}
	if !reflect.DeepEqual(deps, wantDeps) {
		t.Fatalf("resolved app deps = %v, want %v", deps, wantDeps)
	}
}

func TestBloodSearchLazyIndexing(t *testing.T) {
	ctx := context.Background()
	tmp := t.TempDir()
	appDir := filepath.Join(tmp, "pkg", "app")
	if err := os.MkdirAll(appDir, 0o755); err != nil {
		t.Fatal(err)
	}
	if err := os.WriteFile(filepath.Join(appDir, "main.blood"), []byte("namespace app\npub fn main() { let _ = calc.square(4) }\n"), 0o644); err != nil {
		t.Fatal(err)
	}

	lang := NewV2().(*bloodLang)
	c := config.New()
	c.RepoRoot = tmp
	rootFile, err := rule.LoadData("BUILD.bazel", "", []byte("# gazelle:blood_search pkg\n"))
	if err != nil {
		t.Fatal(err)
	}
	if err := lang.Configure(ctx, config.ConfigureArgs{Config: c, File: rootFile}); err != nil {
		t.Fatal(err)
	}
	res, err := lang.Generate(ctx, language.GenerateArgs{
		Config:       c,
		Dir:          appDir,
		Rel:          "pkg/app",
		RegularFiles: []string{"main.blood"},
	})
	if err != nil {
		t.Fatal(err)
	}
	wantRels := []string{"pkg/calc"}
	if !reflect.DeepEqual(res.RelsToIndex, wantRels) {
		t.Fatalf("RelsToIndex = %v, want %v", res.RelsToIndex, wantRels)
	}
}
