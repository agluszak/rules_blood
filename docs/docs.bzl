"""Helpers for generating Stardoc API docs and verifying committed markdown files stay up to date."""

load("@bazel_skylib//rules:diff_test.bzl", "diff_test")
load("@stardoc//stardoc:stardoc.bzl", "stardoc")

def stardoc_with_diff_test(name, input, deps, target_compatible_with = []):
    """Generate `<name>.gen.md` via Stardoc and add a `<name>_diff_test` against `<name>.md`."""
    stardoc(
        name = name + "_gen",
        out = name + ".gen.md",
        input = input,
        tags = ["manual"],
        target_compatible_with = target_compatible_with,
        deps = deps,
    )

    diff_test(
        name = name + "_diff_test",
        size = "small",
        failure_message = "Documentation in docs/{}.md is out of date. Run `bazelisk run //docs:update` to regenerate.".format(name),
        file1 = name + ".md",
        file2 = ":" + name + "_gen",
        target_compatible_with = target_compatible_with,
    )
