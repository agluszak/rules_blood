package blood

import (
	"reflect"
	"testing"
)

func TestParseBloodSource(t *testing.T) {
	src := `
// comment mentioning fake.pkg should be ignored
namespace demo.app;

@export("demo_calc")
pub fn demo_calc(a: i64) -> i64 {
    let s = "ignored.in.string"
    math.double(a) + bazel.runfiles.helper()
}

pub fn main() {
    let _ = demo_calc(21)
}

pub fn bench_calc(mut b: std.perf.Bencher) -> u64 {
    0u64
}

test "calc works" {
    assert demo_calc(1) == 2
}
`
	got := ParseBloodSource("app.blood", src)
	if got.Namespace != "demo.app" {
		t.Fatalf("Namespace = %q, want demo.app", got.Namespace)
	}
	if !got.HasMain {
		t.Fatalf("expected HasMain = true")
	}
	if !got.HasTests {
		t.Fatalf("expected HasTests = true")
	}
	if !got.HasBench {
		t.Fatalf("expected HasBench = true")
	}
	wantSyms := []string{"demo_calc"}
	if !reflect.DeepEqual(got.ExportSyms, wantSyms) {
		t.Fatalf("ExportSyms = %v, want %v", got.ExportSyms, wantSyms)
	}
	wantRefs := []string{"bazel", "bazel.runfiles", "math"}
	if !reflect.DeepEqual(got.RefPrefixes, wantRefs) {
		t.Fatalf("RefPrefixes = %v, want %v", got.RefPrefixes, wantRefs)
	}
}

func TestInterpolationsHoldReferences(t *testing.T) {
	src := "namespace app\n" +
		"pub fn f() -> str { \"a ${csv.quote(\"x} other.name\")} b not.code\" }\n"
	got := ParseBloodSource("app.blood", src).RefPrefixes
	if want := []string{"csv"}; !reflect.DeepEqual(got, want) {
		t.Fatalf("RefPrefixes = %v, want %v", got, want)
	}
}

func TestParsePackageManifest(t *testing.T) {
	manifest := `
/// Package manifest
Package {
    name: "my.lib"
    src: "src"
    caps: [.Fs, .Stdio]
    deps: [
        Dep { name: "math", caps: [] }
        Dep { name: "csv" }
    ]
    ffi: Ffi {
        symbols: ["c_add"]
        common: Link {
            c_sources: ["shim.c"]
        }
    }
}
`
	got := ParsePackageManifest(manifest)
	if !got.Present || got.Name != "my.lib" || got.SrcRoot != "src" {
		t.Fatalf("unexpected manifest header: %+v", got)
	}
	if !got.HasCaps || !reflect.DeepEqual(got.Caps, []string{"Fs", "Stdio"}) {
		t.Fatalf("unexpected caps: %+v", got.Caps)
	}
	if !reflect.DeepEqual(got.Deps, []string{"csv", "math"}) {
		t.Fatalf("unexpected deps: %v", got.Deps)
	}
	if !reflect.DeepEqual(got.FFISymbols, []string{"c_add"}) {
		t.Fatalf("unexpected ffi symbols: %v", got.FFISymbols)
	}
	if !reflect.DeepEqual(got.CSources, []string{"shim.c"}) {
		t.Fatalf("unexpected c_sources: %v", got.CSources)
	}
}
