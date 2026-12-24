"""Implementation of the `blood_toolchain` and `blood_path_toolchain` rules."""

load("//blood/private/common:escape_label.bzl", "escape_label", "is_absolute_path", "rlocation_path")
load("//blood/private/common:windows_action.bzl", "run_batch", "version_script")
load("//blood/private/providers:blood_toolchain_info.bzl", "BloodToolchainInfo")

_ExecPlatformInfo = provider(
    doc = "Captures the execution platform label for disambiguating toolchain validation outputs.",
    fields = {"label": "Label: execution platform label."},
)

def _blood_validation_exec_platform_impl(ctx):
    return [_ExecPlatformInfo(label = ctx.fragments.platform.platform)]

blood_validation_exec_platform = rule(
    implementation = _blood_validation_exec_platform_impl,
    fragments = ["platform"],
    doc = "Internal helper rule capturing the execution platform for toolchain validation actions.",
)

_VALIDATION_ATTRS = {
    "_validation_exec_platform": attr.label(
        default = Label("//blood/private:blood_validation_exec_platform"),
        cfg = "exec",
    ),
}

def _runs_on_windows(blood_exe_path):
    return blood_exe_path.lower().endswith(".exe")

def _validate_blood_version(ctx, *, blood_exe, tools, version):
    exec_platform = ctx.attr._validation_exec_platform[_ExecPlatformInfo].label
    output = ctx.actions.declare_file("{}/{}.version_validation".format(
        ctx.label.name,
        escape_label(exec_platform),
    ))
    progress_message = "Validating Blood toolchain version %{label}"
    path = blood_exe if type(blood_exe) == "string" else blood_exe.path
    if _runs_on_windows(path):
        run_batch(
            ctx,
            script = ctx.actions.declare_file(output.basename + ".bat", sibling = output),
            lines = version_script(blood = path, version = version, out = output.path),
            outputs = [output],
            tools = tools,
            mnemonic = "BloodVersionValidation",
            progress_message = progress_message,
        )
        return output

    args = ctx.actions.args()
    args.add_all([blood_exe, version, output])
    ctx.actions.run_shell(
        outputs = [output],
        tools = tools,
        arguments = [args],
        command = "\n".join([
            "set -eu",
            'actual_line="$(BLOOD_TOOLCHAIN=local BLOOD_TOOLCHAIN_AUTO=0 BLOOD_OFFLINE=1 BLOOD_CALLS=off "$1" --version | head -n 1)"',
            'case "$actual_line" in',
            '  "blood $2"|"blood $2 "*) ;;',
            "  *)",
            '    echo "Blood toolchain version mismatch. Expected \'blood $2 ...\' but got \'$actual_line\'." >&2',
            "    exit 1",
            "    ;;",
            "esac",
            'printf "%s\\n" "$actual_line" > "$3"',
        ]),
        mnemonic = "BloodVersionValidation",
        progress_message = progress_message,
    )
    return output

def _blood_toolchain_impl(ctx):
    blood_exe = ctx.executable.blood_exe
    blood_dev_exe = ctx.executable.blood_dev_exe
    sysroot = ctx.file.std_store_sysroot
    std_store_dir = sysroot.dirname
    version = ctx.attr.version

    validation = _validate_blood_version(
        ctx,
        blood_exe = blood_exe,
        tools = [blood_exe],
        version = version,
    )

    std_store_files = depset(
        direct = [sysroot],
        transitive = [t[DefaultInfo].files for t in ctx.attr.std_store_files],
    )
    direct_tools = [blood_exe, validation]
    if blood_dev_exe != None:
        direct_tools.append(blood_dev_exe)

    all_files = depset(
        direct = direct_tools,
        transitive = [std_store_files],
    )

    runfiles_blood = rlocation_path(ctx.workspace_name, blood_exe)
    runfiles_sysroot = rlocation_path(ctx.workspace_name, sysroot)
    runfiles_std_store_dir = runfiles_sysroot.rpartition("/")[0]

    info = BloodToolchainInfo(
        blood_exe = blood_exe,
        blood_exe_path = blood_exe.path,
        blood_dev_exe = blood_dev_exe,
        std_store_dir = std_store_dir,
        std_store_files = std_store_files,
        version = version,
        cc = ctx.attr.cc,
        wasm_ld = ctx.attr.wasm_ld,
        validation = validation,
        all_files = all_files,
        runfiles_blood_path = runfiles_blood,
        runfiles_std_store_dir = runfiles_std_store_dir,
        is_path_toolchain = False,
        exec_windows = _runs_on_windows(blood_exe.path),
    )

    template_variables = platform_common.TemplateVariableInfo({
        "BLOOD_BIN": blood_exe.path,
        "BLOOD_STD_STORE": std_store_dir,
        "BLOOD_VERSION": version,
    })

    default = DefaultInfo(
        files = all_files,
        runfiles = ctx.runfiles(transitive_files = all_files),
    )

    toolchain_info = platform_common.ToolchainInfo(
        blood_toolchain_info = info,
        template_variables = template_variables,
        default = default,
    )

    return [
        default,
        info,
        toolchain_info,
        template_variables,
        OutputGroupInfo(_validation = depset([validation])),
    ]

def _blood_path_toolchain_impl(ctx):
    blood_exe_path = ctx.attr.blood_exe_path
    std_store_path = ctx.attr.std_store_path
    version = ctx.attr.version

    if not is_absolute_path(blood_exe_path):
        fail("blood_exe_path must be an absolute path, got '{}'.".format(blood_exe_path))
    if not is_absolute_path(std_store_path):
        fail("std_store_path must be an absolute path, got '{}'.".format(std_store_path))

    validation = _validate_blood_version(
        ctx,
        blood_exe = blood_exe_path,
        tools = [],
        version = version,
    )

    all_files = depset([validation])
    info = BloodToolchainInfo(
        blood_exe = None,
        blood_exe_path = blood_exe_path,
        blood_dev_exe = None,
        std_store_dir = std_store_path,
        std_store_files = depset(),
        version = version,
        cc = ctx.attr.cc,
        wasm_ld = ctx.attr.wasm_ld,
        validation = validation,
        all_files = all_files,
        runfiles_blood_path = blood_exe_path,
        runfiles_std_store_dir = std_store_path,
        is_path_toolchain = True,
        exec_windows = _runs_on_windows(blood_exe_path),
    )

    template_variables = platform_common.TemplateVariableInfo({
        "BLOOD_BIN": blood_exe_path,
        "BLOOD_STD_STORE": std_store_path,
        "BLOOD_VERSION": version,
    })

    default = DefaultInfo(
        files = all_files,
        runfiles = ctx.runfiles(transitive_files = all_files),
    )

    toolchain_info = platform_common.ToolchainInfo(
        blood_toolchain_info = info,
        template_variables = template_variables,
        default = default,
    )

    return [
        default,
        info,
        toolchain_info,
        template_variables,
        OutputGroupInfo(_validation = depset([validation])),
    ]

blood_toolchain = rule(
    implementation = _blood_toolchain_impl,
    attrs = {
        "blood_exe": attr.label(
            doc = "Hermetic `blood` compiler executable for the execution platform.",
            mandatory = True,
            allow_single_file = True,
            executable = True,
            cfg = "exec",
        ),
        "blood_dev_exe": attr.label(
            doc = "Optional `blood-dev` executable bundled with the Blood SDK.",
            allow_single_file = True,
            executable = True,
            cfg = "exec",
        ),
        "std_store_sysroot": attr.label(
            doc = "The `std-store/sysroot.k2` file inside the Blood SDK.",
            mandatory = True,
            allow_single_file = True,
        ),
        "std_store_files": attr.label_list(
            doc = "All files belonging to the Blood SDK's precompiled `std-store` directory.",
            mandatory = True,
            allow_files = True,
        ),
        "version": attr.string(
            doc = "Expected Blood compiler version (e.g. `0.0.22`).",
            mandatory = True,
        ),
        "cc": attr.string(
            doc = "Optional default Clang path passed via `BLOOD_CC`.",
            default = "",
        ),
        "wasm_ld": attr.string(
            doc = "Optional default `wasm-ld` path passed via `BLOOD_WASM_LD`.",
            default = "",
        ),
    } | _VALIDATION_ATTRS,
    doc = """\
Defines a hermetic Blood compiler toolchain for an execution platform.

Pair this rule with a `toolchain()` target referencing
`@rules_blood//blood:toolchain_type`. Most users should configure toolchains via
the `blood` module extension in `@rules_blood//blood:extensions.bzl` instead of
instantiating this rule directly.
""",
)

blood_path_toolchain = rule(
    implementation = _blood_path_toolchain_impl,
    attrs = {
        "blood_exe_path": attr.string(
            doc = "Absolute path to an existing `blood` compiler executable on the execution machine.",
            mandatory = True,
        ),
        "std_store_path": attr.string(
            doc = "Absolute path to the matching `std-store` directory on the execution machine.",
            mandatory = True,
        ),
        "version": attr.string(
            doc = "Expected Blood compiler version (e.g. `0.0.22`).",
            mandatory = True,
        ),
        "cc": attr.string(
            doc = "Optional default Clang path passed via `BLOOD_CC`.",
            default = "",
        ),
        "wasm_ld": attr.string(
            doc = "Optional default `wasm-ld` path passed via `BLOOD_WASM_LD`.",
            default = "",
        ),
    } | _VALIDATION_ATTRS,
    doc = """\
Defines a non-hermetic Blood compiler toolchain backed by absolute host paths.

Useful when pointing Bazel at a locally built or pre-installed Blood compiler.
""",
)
