"""Bootstrap binary rule for building internal tools (like `blood_worker`) without worker cycles."""

load(
    "//blood/private/common:blood_build.bzl",
    "BLOOD_TARGET_TOOLCHAIN_TYPE",
    "BLOOD_TOOLCHAIN_TYPE",
    "BUILD_MODE_ATTRS",
    "FRAGMENTS",
    "PACKAGE_ATTRS",
    "collect_blood_package",
    "collect_runfiles",
    "register_blood_action",
    "resolve_build_flags",
    "resolve_tool_env",
    "stage_blood_workspace",
)
load("//blood/private/common:cc_helper.bzl", "cc_helper")

def _bootstrap_transition_impl(_, __):
    return {
        "//blood/settings:bootstrapped": False,
    }

_bootstrap_transition = transition(
    implementation = _bootstrap_transition_impl,
    inputs = [],
    outputs = ["//blood/settings:bootstrapped"],
)

# Exclude `_blood_worker` so bootstrap tools never create a dependency cycle on themselves.
_ATTRS = {
    k: v
    for k, v in (PACKAGE_ATTRS | BUILD_MODE_ATTRS).items()
    if k != "_blood_worker"
} | {
    "entry": attr.string(default = ""),
}

def _blood_bootstrap_binary_impl(ctx):
    pkg = collect_blood_package(ctx)
    entry = ctx.attr.entry or "{}.main".format(pkg.name)
    env_info = resolve_tool_env(ctx)
    staged = stage_blood_workspace(ctx, root_pkg = pkg, suffix = "bootstrap_bin", entry = entry)

    exe_file = ctx.actions.declare_file(ctx.label.name + env_info.target.exe_ext)
    build_flags = resolve_build_flags(ctx, env_info)

    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = ["build", entry, "--emit", "exe"] + build_flags,
        outputs = [exe_file],
        out_file = exe_file,
        mnemonic = "BloodBootstrapBinary",
        progress_message = "Building Blood bootstrap tool %{label}",
        allow_worker = False,
    )

    return [
        DefaultInfo(
            executable = exe_file,
            files = depset([exe_file]),
            runfiles = collect_runfiles(ctx),
        ),
        pkg,
    ]

blood_bootstrap_binary = rule(
    implementation = _blood_bootstrap_binary_impl,
    cfg = _bootstrap_transition,
    attrs = _ATTRS,
    executable = True,
    fragments = FRAGMENTS,
    toolchains = [
        BLOOD_TOOLCHAIN_TYPE,
        BLOOD_TARGET_TOOLCHAIN_TYPE,
        config_common.toolchain_type(cc_helper.CC_TOOLCHAIN_TYPE, mandatory = False),
    ],
    doc = "Internal binary rule with `bootstrapped = False` transition for building `blood_worker` without dependency cycles.",
)
