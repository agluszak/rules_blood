package blood

import (
	"os"
	"path/filepath"
	"regexp"
	"sort"
	"strings"
)

// FileInfo captures static metadata extracted from a single `.blood` source file.
type FileInfo struct {
	RelPath      string
	Namespace    string
	HasMain      bool
	HasTests     bool
	HasBench     bool
	ExportSyms   []string
	RefPrefixes  []string
}

// ManifestInfo captures metadata parsed from an optional `package.blood` file.
type ManifestInfo struct {
	Present    bool
	Name       string
	SrcRoot    string
	Entry      string
	HasCaps    bool
	Caps       []string
	Deps       []string
	FFISymbols []string
	CSources   []string
}

var (
	reNamespace  = regexp.MustCompile(`(?m)^\s*namespace\s+([A-Za-z_][A-Za-z0-9_.\-]*)`)
	rePubMain    = regexp.MustCompile(`(?m)^\s*pub\s+fn\s+main\s*\(`)
	reTestDecl   = regexp.MustCompile(`(?m)^\s*test\s+"`)
	reBenchDecl  = regexp.MustCompile(`(?m)^\s*pub\s+fn\s+bench_[A-Za-z0-9_]*\s*\(`)
	reExportAttr = regexp.MustCompile(`@export\(\s*"([^"]+)"\s*\)`)
	reQualIdent  = regexp.MustCompile(`\b([a-z_][a-z0-9_]*(?:\.[a-z_][a-z0-9_]*)*)\.[A-Za-z_][A-Za-z0-9_]*`)

	rePkgName   = regexp.MustCompile(`(?m)\bname\s*:\s*"([^"]+)"`)
	rePkgSrc    = regexp.MustCompile(`(?m)\bsrc\s*:\s*"([^"]+)"`)
	rePkgEntry  = regexp.MustCompile(`(?m)\bentry\s*:\s*"([^"]+)"`)
	rePkgCaps   = regexp.MustCompile(`(?s)\bcaps\s*:\s*\[([^\]]*)\]`)
	reDepName   = regexp.MustCompile(`Dep\s*\{[^}]*\bname\s*:\s*"([^"]+)"`)
	reFFISyms   = regexp.MustCompile(`(?s)\bsymbols\s*:\s*\[([^\]]*)\]`)
	reCSources  = regexp.MustCompile(`(?s)\bc_sources\s*:\s*\[([^\]]*)\]`)
	reQuotedStr = regexp.MustCompile(`"([^"]+)"`)
	reDotCap    = regexp.MustCompile(`\.([A-Za-z]+)`)
)

var ignoredRootIdents = map[string]bool{
	"std":       true,
	"self":      true,
	"super":     true,
	"true":      true,
	"false":     true,
	"let":       true,
	"mut":       true,
	"pub":       true,
	"priv":      true,
	"fn":        true,
	"struct":    true,
	"enum":      true,
	"match":     true,
	"if":        true,
	"else":      true,
	"for":       true,
	"while":     true,
	"loop":      true,
	"return":    true,
	"try":       true,
	"catch":     true,
	"fail":      true,
	"provide":   true,
	"needs":     true,
	"fails":     true,
	"namespace": true,
	"import":    true,
	"as":        true,
	"is":        true,
	"in":        true,
	"move":      true,
	"view":      true,
	"assert":    true,
	"defer":     true,
	"scope":     true,
	"fork":      true,
	"const":     true,
	"type":      true,
	"trait":     true,
	"impl":      true,
}

// interpolationEnd returns the index of the brace that closes the interpolation whose code starts at
// `start`, or the end of `src` if there is none.
func interpolationEnd(src string, start int) int {
	depth := 1
	for i := start; i < len(src); i++ {
		switch src[i] {
		case '{':
			depth++
		case '}':
			depth--
			if depth == 0 {
				return i
			}
		case '"':
			for i++; i < len(src) && src[i] != '"'; i++ {
				if src[i] == '\\' {
					i++
				} else if src[i] == '$' && i+1 < len(src) && src[i+1] == '{' {
					i = interpolationEnd(src, i+2)
				}
			}
		}
	}
	return len(src)
}

func stripBloodCommentsAndStrings(src string) string {
	var b strings.Builder
	b.Grow(len(src))
	inStr := false
	escaped := false
	inLineComment := false
	blockDepth := 0
	for i := 0; i < len(src); i++ {
		ch := src[i]
		var next byte
		if i+1 < len(src) {
			next = src[i+1]
		}
		if inLineComment {
			if ch == '\n' {
				inLineComment = false
				b.WriteByte('\n')
			}
			continue
		}
		if blockDepth > 0 {
			if ch == '/' && next == '*' {
				blockDepth++
				i++
			} else if ch == '*' && next == '/' {
				blockDepth--
				i++
			} else if ch == '\n' {
				b.WriteByte('\n')
			}
			continue
		}
		if inStr {
			if escaped {
				escaped = false
			} else if ch == '\\' {
				escaped = true
			} else if ch == '"' {
				inStr = false
			} else if ch == '$' && next == '{' {
				// An interpolation holds code, possibly with strings of its own.
				end := interpolationEnd(src, i+2)
				b.WriteByte(' ')
				b.WriteString(stripBloodCommentsAndStrings(src[i+2 : end]))
				b.WriteByte(' ')
				i = end
			}
			continue
		}
		if ch == '/' && next == '/' {
			inLineComment = true
			i++
			continue
		}
		if ch == '/' && next == '*' {
			blockDepth++
			i++
			continue
		}
		if ch == '"' {
			inStr = true
			b.WriteByte(' ')
			continue
		}
		b.WriteByte(ch)
	}
	return b.String()
}

// ParseBloodSource extracts namespace, entrypoint, test, bench, export, and
// candidate cross-package reference prefixes from a Blood source file.
func ParseBloodSource(relPath, content string) FileInfo {
	info := FileInfo{RelPath: relPath}
	if m := reNamespace.FindStringSubmatch(content); len(m) == 2 {
		info.Namespace = m[1]
	}
	info.HasMain = rePubMain.MatchString(content)
	info.HasTests = reTestDecl.MatchString(content)
	info.HasBench = reBenchDecl.MatchString(content)

	seenSyms := map[string]bool{}
	for _, m := range reExportAttr.FindAllStringSubmatch(content, -1) {
		if len(m) == 2 && !seenSyms[m[1]] {
			seenSyms[m[1]] = true
			info.ExportSyms = append(info.ExportSyms, m[1])
		}
	}
	sort.Strings(info.ExportSyms)

	// Scan stripped code for qualified external package references like `math.add` or `bazel.runfiles.Runfiles`.
	clean := stripBloodCommentsAndStrings(content)
	// Strip namespace header lines so own namespace isn't treated as an external ref.
	clean = reNamespace.ReplaceAllString(clean, "")
	seenRefs := map[string]bool{}
	for _, m := range reQualIdent.FindAllStringSubmatch(clean, -1) {
		if len(m) != 2 {
			continue
		}
		prefix := m[1]
		segs := strings.Split(prefix, ".")
		if len(segs) == 0 || ignoredRootIdents[segs[0]] {
			continue
		}
		// Record both the full prefix (e.g. `bazel.runfiles`) and top-level segment (`math`),
		// excluding the file's own namespace.
		for k := 1; k <= len(segs); k++ {
			cand := strings.Join(segs[:k], ".")
			if cand == info.Namespace || strings.HasPrefix(info.Namespace, cand+".") {
				continue
			}
			if !seenRefs[cand] {
				seenRefs[cand] = true
				info.RefPrefixes = append(info.RefPrefixes, cand)
			}
		}
	}
	sort.Strings(info.RefPrefixes)
	return info
}

// ParsePackageManifest extracts package metadata from `package.blood` content.
func ParsePackageManifest(content string) ManifestInfo {
	info := ManifestInfo{Present: true}
	// Strip // comments before matching.
	lines := strings.Split(content, "\n")
	cleaned := make([]string, 0, len(lines))
	for _, l := range lines {
		if idx := strings.Index(l, "//"); idx >= 0 {
			l = l[:idx]
		}
		cleaned = append(cleaned, l)
	}
	body := strings.Join(cleaned, "\n")

	if m := rePkgName.FindStringSubmatch(body); len(m) == 2 {
		info.Name = m[1]
	}
	if m := rePkgSrc.FindStringSubmatch(body); len(m) == 2 {
		if m[1] != "." {
			info.SrcRoot = m[1]
		}
	}
	if m := rePkgEntry.FindStringSubmatch(body); len(m) == 2 {
		info.Entry = m[1]
	}
	if m := rePkgCaps.FindStringSubmatch(body); len(m) == 2 {
		info.HasCaps = true
		for _, cm := range reDotCap.FindAllStringSubmatch(m[1], -1) {
			if len(cm) == 2 {
				info.Caps = append(info.Caps, cm[1])
			}
		}
	}
	seenDeps := map[string]bool{}
	for _, m := range reDepName.FindAllStringSubmatch(body, -1) {
		if len(m) == 2 && !seenDeps[m[1]] {
			seenDeps[m[1]] = true
			info.Deps = append(info.Deps, m[1])
		}
	}
	sort.Strings(info.Deps)

	if m := reFFISyms.FindStringSubmatch(body); len(m) == 2 {
		for _, sm := range reQuotedStr.FindAllStringSubmatch(m[1], -1) {
			if len(sm) == 2 {
				info.FFISymbols = append(info.FFISymbols, sm[1])
			}
		}
	}
	if m := reCSources.FindStringSubmatch(body); len(m) == 2 {
		for _, sm := range reQuotedStr.FindAllStringSubmatch(m[1], -1) {
			if len(sm) == 2 {
				info.CSources = append(info.CSources, sm[1])
			}
		}
	}
	return info
}

func readFileIfExists(path string) (string, bool) {
	data, err := os.ReadFile(path)
	if err != nil {
		return "", false
	}
	return string(data), true
}

func isTestSourceName(name string) bool {
	base := filepath.Base(name)
	return strings.HasSuffix(base, "_tests.blood") ||
		strings.HasSuffix(base, "_test.blood") ||
		base == "tests.blood" ||
		base == "test.blood"
}

func isBenchSourceName(name string) bool {
	base := filepath.Base(name)
	return strings.HasSuffix(base, "_bench.blood") || base == "bench.blood"
}
