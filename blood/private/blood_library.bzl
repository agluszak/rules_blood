"""Implementation of the `blood_library` rule."""

load(
    "//blood/private/common:blood_build.bzl",
    "BLOOD_ONLY_TOOLCHAINS",
    "PACKAGE_ATTRS",
    "collect_blood_package",
    "collect_runfiles",
    "register_check_and_lint_actions",
    "resolve_tool_env",
    "stage_blood_workspace",
)

DOC = """\
Defines a Blood library package.

Blood compiles packages together at link/use sites (`blood_binary`,
`blood_static_library`, `blood_shared_library`, `blood_test`), and
`blood_library` additionally registers a Bazel validation action (`BloodCheck`)
so `bazel build //pkg:my_lib` verifies types and ownership automatically
without blocking downstream compilation actions.

Request `--output_groups=blood_lint` to run `blood lint` on the library.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_library")

blood_library(
    name = "math",
    srcs = ["math.blood"],
)
```
"""

ATTRS = PACKAGE_ATTRS | {
    "check": attr.bool(
        doc = "Register a `BloodCheck` validation action when building this library (also controlled globally by `--@rules_blood//blood/settings:check_libraries`).",
        default = True,
    ),
}

def _blood_library_impl(ctx):
    pkg = collect_blood_package(ctx)
    env_info = resolve_tool_env(ctx, need_cc = False)
    staged = stage_blood_workspace(ctx, root_pkg = pkg, suffix = "lib")
    check_marker, lint_marker = register_check_and_lint_actions(
        ctx,
        env_info = env_info,
        staged = staged,
    )

    runfiles = collect_runfiles(ctx)
    default_info = DefaultInfo(
        files = pkg.srcs,
        runfiles = runfiles,
    )

    output_groups = {
        "blood_check": depset([check_marker]),
        "blood_lint": depset([lint_marker]),
    }
    if ctx.attr.check and env_info.settings.check_libraries:
        output_groups["_validation"] = depset([check_marker])

    return [
        default_info,
        pkg,
        OutputGroupInfo(**output_groups),
    ]

blood_library = rule(
    implementation = _blood_library_impl,
    attrs = ATTRS,
    toolchains = BLOOD_ONLY_TOOLCHAINS,
    doc = DOC,
)
