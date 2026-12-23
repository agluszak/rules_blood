package blood

import (
	"context"
	"errors"
	"fmt"
	"path"
	"strings"

	"github.com/bazel-contrib/bazel-gazelle/v2/config"
)

const bloodName = "blood"

// bloodConfig holds per-directory Gazelle configuration for Blood targets.
type bloodConfig struct {
	enabled    bool
	emitLint   bool
	testSize   string
	visibility string
	searchDirs []string
}

func newBloodConfig() *bloodConfig {
	return &bloodConfig{
		enabled:  true,
		emitLint: true,
		testSize: "small",
	}
}

func (bc *bloodConfig) clone() *bloodConfig {
	cp := *bc
	if len(bc.searchDirs) > 0 {
		cp.searchDirs = append([]string(nil), bc.searchDirs...)
	}
	return &cp
}

func getBloodConfig(c *config.Config) *bloodConfig {
	if raw, ok := c.Exts[bloodName]; ok {
		return raw.(*bloodConfig)
	}
	bc := newBloodConfig()
	c.Exts[bloodName] = bc
	return bc
}

func (*bloodLang) KnownDirectives() []string {
	return []string{
		"blood_enabled",
		"blood_lint",
		"blood_search",
		"blood_test_size",
		"blood_visibility",
	}
}

func (*bloodLang) Configure(ctx context.Context, args config.ConfigureArgs) error {
	if err := ctx.Err(); err != nil {
		return err
	}
	parent := getBloodConfig(args.Config)
	bc := parent.clone()
	args.Config.Exts[bloodName] = bc

	if args.File == nil {
		return nil
	}
	var errs []error
	for _, d := range args.File.Directives {
		val := strings.TrimSpace(d.Value)
		switch d.Key {
		case "blood_enabled":
			switch strings.ToLower(val) {
			case "true", "yes", "1":
				bc.enabled = true
			case "false", "no", "0":
				bc.enabled = false
			default:
				errs = append(errs, fmt.Errorf("%s: invalid # gazelle:blood_enabled value %q (expected true/false)", args.File.Path, val))
			}
		case "blood_lint":
			switch strings.ToLower(val) {
			case "true", "yes", "1":
				bc.emitLint = true
			case "false", "no", "0":
				bc.emitLint = false
			default:
				errs = append(errs, fmt.Errorf("%s: invalid # gazelle:blood_lint value %q (expected true/false)", args.File.Path, val))
			}
		case "blood_search":
			if val == "" {
				errs = append(errs, fmt.Errorf("%s: # gazelle:blood_search requires a directory path", args.File.Path))
				continue
			}
			clean := path.Clean(strings.TrimPrefix(val, "/"))
			if clean == "." {
				clean = ""
			}
			bc.searchDirs = append(bc.searchDirs, clean)
		case "blood_test_size":
			switch val {
			case "small", "medium", "large", "enormous":
				bc.testSize = val
			default:
				errs = append(errs, fmt.Errorf("%s: invalid # gazelle:blood_test_size value %q", args.File.Path, val))
			}
		case "blood_visibility":
			bc.visibility = val
		}
	}
	return errors.Join(errs...)
}
