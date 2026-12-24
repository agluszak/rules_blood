"""Shared package staging, compilation, checking, and linting helpers for Blood rules."""

load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")
load("//blood/private:settings.bzl", "LTO_VALUES", "OPT_VALUES", "SANITIZER_VALUES", "SYMBOLS_VALUES", "validate_pgo")
load("//blood/private/common:cc_helper.bzl", "cc_helper")
load("//blood/private/common:data.bzl", "blood_collect_data", "blood_create_runfiles")
load(
    "//blood/private/common:escape_label.bzl",
    "package_dir_name",
    "package_relative_path",
    "rlocation_path",
    "validate_package_name",
)
load(
    "//blood/private/common:filetypes.bzl",
    "BLOOD_SOURCE_EXTENSIONS",
    "C_HEADER_EXTENSIONS",
    "C_SOURCE_EXTENSIONS",
)
load(
    "//blood/private/common:manifest.bzl",
    "UNCONSTRAINED_CAPS",
    "parse_dep_caps",
    "render_package_manifest",
    "render_workspace_manifest",
    "validate_caps",
)
load("//blood/private/common:windows_action.bzl", "compile_script", "run_batch")
load("//blood/private/providers:blood_package_info.bzl", "BloodPackageInfo")
load("//blood/private/providers:blood_settings_info.bzl", "BloodSettingsInfo")

BLOOD_TOOLCHAIN_TYPE = "//blood:toolchain_type"
BLOOD_TARGET_TOOLCHAIN_TYPE = "//blood/target:toolchain_type"

BLOOD_ONLY_TOOLCHAINS = [
    BLOOD_TOOLCHAIN_TYPE,
    BLOOD_TARGET_TOOLCHAIN_TYPE,
]

TOOLCHAINS = [
    BLOOD_TOOLCHAIN_TYPE,
    BLOOD_TARGET_TOOLCHAIN_TYPE,
    config_common.toolchain_type(cc_helper.CC_TOOLCHAIN_TYPE, mandatory = False),
]

FRAGMENTS = ["cpp"]

PACKAGE_ATTRS = {
    "srcs": attr.label_list(
        doc = "Blood (`.blood`) source files belonging to this package.",
        allow_files = BLOOD_SOURCE_EXTENSIONS,
        default = [],
    ),
    "package_name": attr.string(
        doc = "Blood package name declared in `package.blood` (defaults to the Bazel target `name`).",
        default = "",
    ),
    "src_root": attr.string(
        doc = "Optional package-relative subdirectory containing `.blood` sources (the `src:` field in `package.blood`).",
        default = "",
    ),
    "manifest": attr.label(
        doc = "Optional explicit `package.blood` file. When omitted, one is generated from rule attributes.",
        allow_single_file = [".blood"],
    ),
    "deps": attr.label_list(
        doc = "Blood library (`BloodPackageInfo`) and C/C++ library (`CcInfo`) dependencies.",
        providers = [[BloodPackageInfo], [CcInfo]],
        default = [],
    ),
    "dep_caps": attr.label_keyed_string_dict(
        doc = "Optional comma-separated Blood capability grants per dependency (e.g. `{':http': 'Fs,Net'}`).",
        providers = [[BloodPackageInfo]],
        default = {},
    ),
    "caps": attr.string_list(
        doc = "Allowed Blood capabilities (e.g. `['Fs', 'Stdio']`). Omit to derive from `needs`; pass `[]` for pure.",
        default = UNCONSTRAINED_CAPS,
    ),
    "ffi_symbols": attr.string_list(
        doc = "Allowed C FFI symbol names or trailing-`*` globs for `extern service` and `@export`.",
        default = [],
    ),
    "allow_libc": attr.bool(
        doc = "Emit an `Ffi {}` block permitting `std.os.Libc` without listing additional FFI symbols.",
        default = False,
    ),
    "c_srcs": attr.label_list(
        doc = "C/ObjC source files compiled by Blood via `Ffi.common.c_sources`.",
        allow_files = C_SOURCE_EXTENSIONS,
        default = [],
    ),
    "c_hdrs": attr.label_list(
        doc = "C/ObjC header files staged alongside `c_srcs`.",
        allow_files = C_HEADER_EXTENSIONS,
        default = [],
    ),
    "c_flags": attr.string_list(
        doc = "C compiler flags passed via `Ffi.common.c_flags`.",
        default = [],
    ),
    "include_dirs": attr.string_list(
        doc = "Package-relative include directories passed via `Ffi.common.include_dirs`.",
        default = [],
    ),
    "libs": attr.string_list(
        doc = "Native library names passed via `Ffi.common.libs` (without leading `-l`).",
        default = [],
    ),
    "lib_dirs": attr.string_list(
        doc = "Package-relative library directories passed via `Ffi.common.lib_dirs`.",
        default = [],
    ),
    "frameworks": attr.string_list(
        doc = "Apple framework names passed via `Ffi.common.frameworks`.",
        default = [],
    ),
    "ld_flags": attr.string_list(
        doc = "Linker flags passed via `Ffi.common.ld_flags` (e.g. `-pthread`, `--export-memory`).",
        default = [],
    ),
    "extra_srcs": attr.label_list(
        doc = "Additional compile-time files staged inside the Blood package directory.",
        allow_files = True,
        default = [],
    ),
    "data": attr.label_list(
        doc = "Files required at runtime and exposed via Bazel runfiles.",
        allow_files = True,
        default = [],
    ),
    "_action_runner": attr.label(
        default = Label("//blood/private/tools:blood_action.sh"),
        allow_single_file = True,
    ),
    "_blood_worker": attr.label(
        default = Label("//blood/private/tools:action_tool"),
        allow_files = True,
        executable = True,
        cfg = "exec",
    ),
    "_settings": attr.label(
        default = Label("//blood/settings:settings"),
        providers = [BloodSettingsInfo],
    ),
}

BUILD_MODE_ATTRS = {
    "mode": attr.string(
        doc = "Override the Blood build mode (`dev` or `release`). Leave empty to follow `//blood/settings:mode`.",
        default = "",
        values = ["", "dev", "release"],
    ),
    "opt": attr.string(
        doc = "Override the optimization level (`0`, `1`, `2`, `3`, `s`, `z`).",
        default = "",
        values = OPT_VALUES,
    ),
    "lto": attr.string(
        doc = "Override LTO mode (`off`, `thin`, `full`). Requires release mode when enabled.",
        default = "",
        values = LTO_VALUES,
    ),
    "pgo": attr.string(
        doc = "Override PGO mode (`off`, `generate`, `generate=<dir>`, or `use=<path>`).",
        default = "",
    ),
    "pgo_profile": attr.label(
        doc = "Optional profile data file passed to `blood build` via `--pgo=use=<path>`.",
        allow_single_file = True,
    ),
    "sanitizer": attr.string(
        doc = "Override sanitizer (`none`, `asan`, `tsan`, `ubsan`).",
        default = "",
        values = [""] + SANITIZER_VALUES,
    ),
    "symbols": attr.string(
        doc = "Control `--symbols` debug info (`auto`, `on`, `off`).",
        default = "auto",
        values = SYMBOLS_VALUES,
    ),
    "bloodopts": attr.string_list(
        doc = "Additional flags passed to `blood build`.",
        default = [],
    ),
}

def sh_quote(s):
    """POSIX single-quote a string safely for shell scripts."""
    return "'" + s.replace("'", "'\\''") + "'"

def collect_blood_package(ctx, *, allow_empty_srcs = False):
    """Build a `BloodPackageInfo` provider from the current rule context.

    Args:
        ctx: Rule context.
        allow_empty_srcs: Whether empty `srcs` is permitted (e.g. `blood_test(lib = ...)`).

    Returns:
        `BloodPackageInfo` provider.
    """
    pkg_name = ctx.attr.package_name or ctx.label.name
    err = validate_package_name(pkg_name)
    if err != None:
        fail("{} (set `package_name` to a valid Blood package name).".format(err))

    if not allow_empty_srcs and not ctx.files.srcs:
        fail("{}: `srcs` must list at least one `.blood` file.".format(ctx.label))

    cap_err, normalized_caps = validate_caps(ctx.attr.caps, attr_name = "caps")
    if cap_err != None:
        fail("{}: {}".format(ctx.label, cap_err))

    blood_deps = []
    blood_dep_by_label = {}
    direct_cdeps = []

    for dep in ctx.attr.deps:
        if BloodPackageInfo in dep:
            info = dep[BloodPackageInfo]
            blood_deps.append(info)
            blood_dep_by_label[dep.label] = info
        elif CcInfo in dep:
            direct_cdeps.append(dep[CcInfo])

    parsed_dep_caps = {}
    for dep_target, raw_caps in ctx.attr.dep_caps.items():
        if dep_target.label not in blood_dep_by_label:
            fail("{}: `dep_caps` key '{}' must also appear in `deps`.".format(ctx.label, dep_target.label))
        derr, dcaps = parse_dep_caps(raw_caps)
        if derr != None:
            fail("{}: {}".format(ctx.label, derr))
        parsed_dep_caps[dep_target.label] = dcaps

    dep_specs = []
    dep_has_ffi = False
    for dep in ctx.attr.deps:
        if BloodPackageInfo not in dep:
            continue
        info = dep[BloodPackageInfo]
        if info.has_ffi:
            dep_has_ffi = True
        if dep.label in parsed_dep_caps:
            eff_caps = tuple(parsed_dep_caps[dep.label])
        elif info.caps != None:
            eff_caps = info.caps
        else:
            eff_caps = ()
        dep_specs.append(struct(
            name = info.name,
            caps = eff_caps,
            allow_ffi = info.has_ffi,
            allow_callbacks = (),
        ))

    direct_has_ffi = bool(
        ctx.attr.ffi_symbols or
        ctx.attr.allow_libc or
        ctx.files.c_srcs or
        ctx.attr.libs or
        ctx.attr.frameworks or
        ctx.attr.ld_flags or
        direct_cdeps,
    )

    direct_files = (
        list(ctx.files.srcs) +
        list(ctx.files.c_srcs) +
        list(ctx.files.c_hdrs) +
        list(ctx.files.extra_srcs) +
        ([ctx.file.manifest] if ctx.file.manifest != None else [])
    )

    return BloodPackageInfo(
        name = pkg_name,
        owner = ctx.label,
        package_dir = package_dir_name(pkg_name),
        bazel_package = ctx.label.package,
        src_root = ctx.attr.src_root,
        srcs = depset(ctx.files.srcs),
        c_srcs = depset(ctx.files.c_srcs),
        c_hdrs = depset(ctx.files.c_hdrs),
        extra_srcs = depset(ctx.files.extra_srcs),
        manifest = ctx.file.manifest,
        caps = tuple(normalized_caps) if normalized_caps != None else None,
        test_caps = None,
        ffi_symbols = tuple(ctx.attr.ffi_symbols),
        allow_libc = ctx.attr.allow_libc,
        c_flags = tuple(ctx.attr.c_flags),
        include_dirs = tuple(ctx.attr.include_dirs),
        libs = tuple(ctx.attr.libs),
        lib_dirs = tuple(ctx.attr.lib_dirs),
        frameworks = tuple(ctx.attr.frameworks),
        ld_flags = tuple(ctx.attr.ld_flags),
        has_ffi = direct_has_ffi or dep_has_ffi,
        dep_specs = tuple(dep_specs),
        direct_cdeps = tuple(direct_cdeps),
        transitive_packages = depset(
            direct = blood_deps,
            transitive = [d.transitive_packages for d in blood_deps],
            order = "postorder",
        ),
        transitive_srcs = depset(
            direct = direct_files,
            transitive = [d.transitive_srcs for d in blood_deps],
        ),
        transitive_cdeps = depset(
            direct = direct_cdeps,
            transitive = [d.transitive_cdeps for d in blood_deps],
        ),
    )

def _dedup_list(items):
    out = []
    seen = {}
    for x in items:
        if x not in seen:
            seen[x] = True
            out.append(x)
    return out

def _stage_file_entries(entries, files, *, bazel_package, member_dir, workspace_name, for_runfiles, seen_dsts):
    for f in files:
        rel = package_relative_path(f, bazel_package)
        dst = "{}/{}".format(member_dir, rel)
        if dst in seen_dsts:
            continue
        seen_dsts[dst] = True
        src = rlocation_path(workspace_name, f) if for_runfiles else f.path
        entries.append("{}\t{}".format(src, dst))

def stage_blood_workspace(
        ctx,
        *,
        root_pkg,
        suffix,
        entry = "",
        extra_root_srcs = [],
        extra_root_c_srcs = [],
        extra_root_c_hdrs = [],
        extra_root_extra_srcs = [],
        extra_root_bazel_package = "",
        extra_root_deps = [],
        extra_root_dep_specs = [],
        extra_root_cdeps = [],
        extra_root_test_caps = None,
        extra_root_ffi_symbols = [],
        extra_root_allow_libc = False,
        extra_root_c_flags = [],
        extra_root_include_dirs = [],
        extra_root_libs = [],
        extra_root_lib_dirs = [],
        extra_root_frameworks = [],
        extra_root_ld_flags = [],
        for_runfiles = False):
    """Generate `workspace.blood`, `package.blood` files, and a staging manifest for all transitive packages.

    Args:
        ctx: Rule context.
        root_pkg: Root `BloodPackageInfo` being compiled or tested.
        suffix: Disambiguating path suffix for generated manifests.
        entry: Optional Blood entry function override for the root package.
        extra_root_srcs: Extra `.blood` files merged into the root package.
        extra_root_c_srcs: Extra C source files merged into the root package.
        extra_root_c_hdrs: Extra C headers merged into the root package.
        extra_root_extra_srcs: Extra compile-time files merged into the root package.
        extra_root_bazel_package: Owning Bazel package path for `extra_root_*` files.
        extra_root_deps: Extra `BloodPackageInfo` dependencies merged into the root package.
        extra_root_dep_specs: Extra rendered `Dep` specs merged into the root package.
        extra_root_cdeps: Extra `CcInfo` dependencies merged into the root package.
        extra_root_test_caps: Optional `test_caps` override for the root package.
        extra_root_ffi_symbols: Extra FFI symbols merged into the root package.
        extra_root_allow_libc: Whether to also permit `std.os.Libc` on the root package.
        extra_root_c_flags: Extra C compiler flags merged into the root package.
        extra_root_include_dirs: Extra C include dirs merged into the root package.
        extra_root_libs: Extra native libraries merged into the root package.
        extra_root_lib_dirs: Extra native library dirs merged into the root package.
        extra_root_frameworks: Extra Apple frameworks merged into the root package.
        extra_root_ld_flags: Extra linker flags merged into the root package.
        for_runfiles: Emit runfiles-relative source paths instead of execroot paths.

    Returns:
        struct(
            manifest_file = File,
            copies = list[(source path, workspace-relative destination)],
            input_files = depset[File],
            member_dir = str,
            root_package_name = str,
        )
    """
    all_pkgs = depset(
        direct = [root_pkg] + list(extra_root_deps),
        transitive = [root_pkg.transitive_packages] + [d.transitive_packages for d in extra_root_deps],
        order = "postorder",
    ).to_list()

    # Validate unique Blood package names across the workspace closure.
    pkgs_by_name = {}
    unique_pkgs = []
    for pkg in all_pkgs:
        existing = pkgs_by_name.get(pkg.name)
        if existing != None:
            if existing.owner != pkg.owner:
                fail(
                    "Duplicate Blood package name '{}' in workspace closure of {}: provided by both {} and {}.".format(
                        pkg.name,
                        ctx.label,
                        existing.owner,
                        pkg.owner,
                    ),
                )
            continue
        pkgs_by_name[pkg.name] = pkg
        unique_pkgs.append(pkg)

    staging_lines = []
    generated_files = []
    cdep_input_depsets = []
    member_dirs = []
    root_member_dir = ""

    for pkg in unique_pkgs:
        is_root = (pkg.name == root_pkg.name)
        member_dir = "pkgs/{}".format(pkg.package_dir)
        member_dirs.append(member_dir)
        if is_root:
            root_member_dir = member_dir

        seen_dsts = {}
        _stage_file_entries(
            staging_lines,
            pkg.srcs.to_list() + pkg.c_srcs.to_list() + pkg.c_hdrs.to_list() + pkg.extra_srcs.to_list(),
            bazel_package = pkg.bazel_package,
            member_dir = member_dir,
            workspace_name = ctx.workspace_name,
            for_runfiles = for_runfiles,
            seen_dsts = seen_dsts,
        )

        pkg_c_src_rels = [package_relative_path(f, pkg.bazel_package) for f in pkg.c_srcs.to_list()]
        pkg_cdeps = list(pkg.direct_cdeps)
        pkg_dep_specs = list(pkg.dep_specs)
        pkg_test_caps = pkg.test_caps
        pkg_ffi_symbols = list(pkg.ffi_symbols)
        pkg_allow_libc = pkg.allow_libc
        pkg_c_flags = list(pkg.c_flags)
        pkg_include_dirs = list(pkg.include_dirs)
        pkg_libs = list(pkg.libs)
        pkg_lib_dirs = list(pkg.lib_dirs)
        pkg_frameworks = list(pkg.frameworks)
        pkg_ld_flags = list(pkg.ld_flags)

        if is_root:
            extra_files = list(extra_root_srcs) + list(extra_root_c_srcs) + list(extra_root_c_hdrs) + list(extra_root_extra_srcs)
            if extra_files:
                _stage_file_entries(
                    staging_lines,
                    extra_files,
                    bazel_package = extra_root_bazel_package,
                    member_dir = member_dir,
                    workspace_name = ctx.workspace_name,
                    for_runfiles = for_runfiles,
                    seen_dsts = seen_dsts,
                )
            for f in extra_root_c_srcs:
                pkg_c_src_rels.append(package_relative_path(f, extra_root_bazel_package))
            pkg_cdeps.extend(extra_root_cdeps)
            existing_dep_names = {d.name: True for d in pkg_dep_specs}
            for ds in extra_root_dep_specs:
                if ds.name != pkg.name and ds.name not in existing_dep_names:
                    existing_dep_names[ds.name] = True
                    pkg_dep_specs.append(ds)
            if extra_root_test_caps != None:
                pkg_test_caps = extra_root_test_caps
            pkg_ffi_symbols = _dedup_list(pkg_ffi_symbols + list(extra_root_ffi_symbols))
            pkg_allow_libc = pkg_allow_libc or extra_root_allow_libc
            pkg_c_flags = pkg_c_flags + list(extra_root_c_flags)
            pkg_include_dirs = _dedup_list(pkg_include_dirs + list(extra_root_include_dirs))
            pkg_libs = _dedup_list(pkg_libs + list(extra_root_libs))
            pkg_lib_dirs = _dedup_list(pkg_lib_dirs + list(extra_root_lib_dirs))
            pkg_frameworks = _dedup_list(pkg_frameworks + list(extra_root_frameworks))
            pkg_ld_flags = _dedup_list(pkg_ld_flags + list(extra_root_ld_flags))

        cdep_info = cc_helper.extract_cdeps_from_cc_infos(pkg_cdeps)
        if cdep_info.archive_entries:
            cdep_input_depsets.append(cdep_info.input_files)
            pkg_lib_dirs = _dedup_list(pkg_lib_dirs + ["_bazel_cdeps"])
            for ae in cdep_info.archive_entries:
                src = rlocation_path(ctx.workspace_name, ae.file) if for_runfiles else ae.file.path
                dst = "{}/{}".format(member_dir, ae.staged_rel_path)
                staging_lines.append("{}\t{}".format(src, dst))
                pkg_libs.append(ae.lib_name)
        if pkg_c_src_rels and cdep_info.header_entries:
            cdep_input_depsets.append(cdep_info.header_input_files)
            pkg_include_dirs = _dedup_list(pkg_include_dirs + cdep_info.include_dirs)
            for he in cdep_info.header_entries:
                src = rlocation_path(ctx.workspace_name, he.file) if for_runfiles else he.file.path
                dst = "{}/{}".format(member_dir, he.staged_rel_path)
                if dst not in seen_dsts:
                    seen_dsts[dst] = True
                    staging_lines.append("{}\t{}".format(src, dst))
        if pkg_c_src_rels and cdep_info.c_flags:
            pkg_c_flags = _dedup_list(pkg_c_flags + cdep_info.c_flags)
        pkg_libs = _dedup_list(pkg_libs + cdep_info.libs)
        pkg_frameworks = _dedup_list(pkg_frameworks + cdep_info.frameworks)
        pkg_ld_flags = _dedup_list(pkg_ld_flags + cdep_info.ld_flags)

        if pkg.manifest != None and not (is_root and (entry or extra_root_dep_specs or extra_root_cdeps)):
            manifest_file = pkg.manifest
        else:
            manifest_file = ctx.actions.declare_file(
                "_blood/{}/{}/pkgs/{}/package.blood".format(ctx.label.name, suffix, pkg.package_dir),
            )
            ctx.actions.write(
                output = manifest_file,
                content = render_package_manifest(
                    name = pkg.name,
                    entry = entry if is_root else "",
                    src_root = pkg.src_root,
                    caps = pkg.caps,
                    test_caps = pkg_test_caps,
                    deps = pkg_dep_specs,
                    ffi_symbols = pkg_ffi_symbols,
                    allow_libc = pkg_allow_libc,
                    c_sources = _dedup_list(pkg_c_src_rels),
                    include_dirs = pkg_include_dirs,
                    c_flags = pkg_c_flags,
                    libs = pkg_libs,
                    lib_dirs = pkg_lib_dirs,
                    frameworks = pkg_frameworks,
                    ld_flags = pkg_ld_flags,
                ),
            )
            generated_files.append(manifest_file)

        manifest_src = rlocation_path(ctx.workspace_name, manifest_file) if for_runfiles else manifest_file.path
        staging_lines.append("{}\t{}/package.blood".format(manifest_src, member_dir))

    ws_file = ctx.actions.declare_file("_blood/{}/{}/workspace.blood".format(ctx.label.name, suffix))
    ctx.actions.write(
        output = ws_file,
        content = render_workspace_manifest(member_dirs),
    )
    generated_files.append(ws_file)
    ws_src = rlocation_path(ctx.workspace_name, ws_file) if for_runfiles else ws_file.path
    staging_lines.append("{}\tworkspace.blood".format(ws_src))

    manifest_list_file = ctx.actions.declare_file("_blood/{}/{}/staging.manifest".format(ctx.label.name, suffix))
    ctx.actions.write(
        output = manifest_list_file,
        content = "\n".join(staging_lines) + "\n",
    )
    generated_files.append(manifest_list_file)

    extra_file_list = (
        list(extra_root_srcs) +
        list(extra_root_c_srcs) +
        list(extra_root_c_hdrs) +
        list(extra_root_extra_srcs)
    )
    input_files = depset(
        direct = generated_files + extra_file_list,
        transitive = [root_pkg.transitive_srcs] + [d.transitive_srcs for d in extra_root_deps] + cdep_input_depsets,
    )

    return struct(
        manifest_file = manifest_list_file,
        copies = [tuple(line.split("\t")) for line in staging_lines],
        input_files = input_files,
        member_dir = root_member_dir,
        root_package_name = root_pkg.name,
    )

def resolve_tool_env(ctx, *, need_cc = True):
    """Resolve Blood toolchain, target info, settings, and optional Clang C compiler.

    Args:
        ctx: Rule context.
        need_cc: Whether to inspect Bazel's optional `cc_toolchain` for Clang/LLD tools.

    Returns:
        struct(
            toolchain = BloodToolchainInfo,
            target = BloodTargetInfo,
            settings = BloodSettingsInfo,
            cc_toolchain = CcToolchainInfo | None,
            feature_configuration = FeatureConfiguration | None,
            cc_path = str,
            cc_tool_files = depset[File],
            wasm_ld = str,
            ld = str,
            cpu = str,
            musl_sysroot = str,
        )
    """
    toolchain = ctx.toolchains[BLOOD_TOOLCHAIN_TYPE].blood_toolchain_info
    target = ctx.toolchains[BLOOD_TARGET_TOOLCHAIN_TYPE].blood_target_info
    settings = ctx.attr._settings[BloodSettingsInfo]

    if need_cc:
        cc_toolchain, feature_configuration = cc_helper.find_cc_toolchain(ctx, mandatory = False)
        clang_tools = cc_helper.resolve_clang_from_cc_toolchain(
            cc_toolchain,
            feature_configuration,
            target_os = target.os,
        )
    else:
        cc_toolchain, feature_configuration = None, None
        clang_tools = struct(cc_path = None, ld_path = None, wasm_ld_path = None, tool_files = depset())

    if settings.cc:
        cc_path = settings.cc
        cc_files = depset()
    elif toolchain.cc:
        cc_path = toolchain.cc
        cc_files = depset()
    elif clang_tools.cc_path:
        cc_path = clang_tools.cc_path
        cc_files = clang_tools.tool_files
    else:
        cc_path = ""
        cc_files = depset()

    wasm_ld = settings.wasm_ld or toolchain.wasm_ld or (clang_tools.wasm_ld_path or "")
    ld = settings.ld or (clang_tools.ld_path or "")

    return struct(
        toolchain = toolchain,
        target = target,
        settings = settings,
        cc_toolchain = cc_toolchain,
        feature_configuration = feature_configuration,
        cc_path = cc_path,
        cc_tool_files = cc_files,
        wasm_ld = wasm_ld,
        ld = ld,
        cpu = settings.cpu,
        musl_sysroot = settings.musl_sysroot,
    )

def resolve_build_flags(ctx, env_info):
    """Resolve effective `blood build` profile, optimization, LTO, sanitizer, and symbol flags.

    Args:
        ctx: Rule context.
        env_info: Struct returned by `resolve_tool_env`.

    Returns:
        List of CLI arguments for `blood build`.
    """
    settings = env_info.settings
    mode = ctx.attr.mode or settings.mode
    opt = ctx.attr.opt or settings.opt
    lto = ctx.attr.lto or settings.lto
    pgo = ctx.attr.pgo or settings.pgo
    sanitizer = ctx.attr.sanitizer or settings.sanitizer

    if ctx.attr.symbols == "on":
        symbols = True
    elif ctx.attr.symbols == "off":
        symbols = False
    else:
        symbols = settings.symbols

    if lto and lto != "off" and mode != "release":
        fail("{}: `lto = '{}'` requires release mode (`mode = 'release'` or `-c opt`).".format(ctx.label, lto))

    pgo_profile = getattr(ctx.file, "pgo_profile", None)
    if pgo_profile != None and pgo:
        fail("{}: cannot set both `pgo` and `pgo_profile`.".format(ctx.label))
    pgo_err = validate_pgo(pgo)
    if pgo_err != None:
        fail("{}: {}".format(ctx.label, pgo_err))

    flags = []
    flags.append("--release" if mode == "release" else "--dev")
    if opt:
        flags.extend(["--opt", opt])
    if lto:
        flags.extend(["--lto", lto])
    if pgo:
        flags.append("--pgo=" + pgo)
    if sanitizer and sanitizer != "none":
        flags.append("--" + sanitizer)
    if symbols:
        flags.append("--symbols")
    flags.extend(["--target", env_info.target.triple])
    flags.extend(settings.bloodopts)
    flags.extend(ctx.attr.bloodopts)
    return flags

def register_blood_action(
        ctx,
        *,
        env_info,
        staged,
        blood_args,
        outputs,
        out_file = None,
        header_file = None,
        marker_file = None,
        pgo_profile = None,
        is_ir = False,
        mnemonic,
        progress_message,
        allow_worker = True):
    """Register a hermetic Bazel action invoking `blood` via `blood_action.sh` or `blood_worker`.

    Windows hosts have no `/bin/sh`, so there `blood_worker` runs every action except building
    `blood_worker` itself, which uses a generated batch script.

    Args:
        ctx: Rule context.
        env_info: Struct returned by `resolve_tool_env`.
        staged: Struct returned by `stage_blood_workspace`.
        blood_args: List of arguments passed directly to `blood`.
        outputs: List of declared output `File`s.
        out_file: Optional primary output `File` (passed via `--out`).
        header_file: Optional generated C header `File` (passed via `--header-out`).
        marker_file: Optional marker `File` touched on success (passed via `--marker-out`).
        pgo_profile: Optional PGO profile `File` (passed via `--pgo-profile` -> `--pgo=use=<abs>`).
        is_ir: Whether `out_file` is an `--emit ir` output directory.
        mnemonic: Bazel action mnemonic.
        progress_message: Bazel action progress message.
        allow_worker: Whether persistent worker execution is permitted for this action.
    """
    windows = env_info.toolchain.exec_windows
    has_tool = allow_worker and env_info.settings.bootstrapped and hasattr(ctx.executable, "_blood_worker")
    use_worker = has_tool and env_info.settings.use_worker
    use_blood_runner = has_tool and not use_worker and (windows or env_info.settings.runner == "blood")

    if windows and not has_tool:
        if header_file != None or pgo_profile != None or is_ir:
            fail("{}: bootstrap actions on Windows support only `out_file` and `marker_file`.".format(ctx.label))
        run_batch(
            ctx,
            script = ctx.actions.declare_file("_blood/{}/{}.bat".format(ctx.label.name, mnemonic)),
            lines = compile_script(
                blood = env_info.toolchain.blood_exe_path,
                std_store = env_info.toolchain.std_store_dir,
                copies = staged.copies,
                blood_args = blood_args,
                out = out_file.path if out_file != None else None,
                marker = marker_file.path if marker_file != None else None,
                cc = env_info.cc_path,
                ld = env_info.ld,
                wasm_ld = env_info.wasm_ld,
                cpu = env_info.cpu,
            ),
            inputs = staged.input_files,
            tools = depset(transitive = [env_info.toolchain.all_files, env_info.cc_tool_files]),
            outputs = outputs,
            mnemonic = mnemonic,
            progress_message = progress_message,
            toolchain = BLOOD_TOOLCHAIN_TYPE,
        )
        return

    args = ctx.actions.args()
    if use_worker or use_blood_runner:
        args.use_param_file("@%s", use_always = True)
        args.set_param_file_format("multiline")
    else:
        args.add(ctx.file._action_runner)

    args.add("--blood", env_info.toolchain.blood_exe_path)
    args.add("--std-store", env_info.toolchain.std_store_dir)
    args.add("--manifest", staged.manifest_file)

    if out_file != None:
        args.add("--out", out_file.path)
    if header_file != None:
        args.add("--header-out", header_file)
    if marker_file != None:
        args.add("--marker-out", marker_file)
    if pgo_profile != None:
        args.add("--pgo-profile", pgo_profile)
    if is_ir:
        args.add("--is-ir")
    if env_info.cc_path:
        args.add("--cc", env_info.cc_path)
    if env_info.wasm_ld:
        args.add("--wasm-ld", env_info.wasm_ld)
    if env_info.ld:
        args.add("--ld", env_info.ld)
    if env_info.cpu:
        args.add("--cpu", env_info.cpu)
    if env_info.musl_sysroot:
        args.add("--musl-sysroot", env_info.musl_sysroot)
    if use_worker or use_blood_runner:
        args.add("--worker-key", "{}::{}".format(ctx.label, mnemonic))

    args.add("--")
    args.add_all(blood_args)

    inputs = depset(
        direct = [pgo_profile] if pgo_profile != None else [],
        transitive = [staged.input_files],
    )

    if use_worker:
        # Bazel replaces a worker whose tools differ. Only some actions need Clang, and Blood itself
        # notices when Clang changes, so Clang is not a tool here.
        tools = depset(
            direct = [ctx.executable._blood_worker],
            transitive = [env_info.toolchain.all_files],
        )
        ctx.actions.run(
            executable = ctx.executable._blood_worker,
            arguments = [args],
            inputs = depset(transitive = [inputs, env_info.cc_tool_files]),
            tools = tools,
            outputs = outputs,
            mnemonic = mnemonic,
            progress_message = progress_message,
            toolchain = BLOOD_TOOLCHAIN_TYPE,
            use_default_shell_env = windows,
            execution_requirements = {
                "supports-workers": "1",
                "supports-multiplex-workers": "1",
                "requires-worker-protocol": "json",
            },
        )
    elif use_blood_runner:
        tools = depset(
            direct = [ctx.executable._blood_worker],
            transitive = [env_info.toolchain.all_files, env_info.cc_tool_files],
        )
        ctx.actions.run(
            executable = ctx.executable._blood_worker,
            arguments = [args],
            inputs = inputs,
            tools = tools,
            outputs = outputs,
            mnemonic = mnemonic,
            progress_message = progress_message,
            toolchain = BLOOD_TOOLCHAIN_TYPE,
            use_default_shell_env = windows,
        )
    else:
        tools = depset(
            direct = [ctx.file._action_runner],
            transitive = [env_info.toolchain.all_files, env_info.cc_tool_files],
        )
        ctx.actions.run(
            executable = "/bin/sh",
            arguments = [args],
            inputs = inputs,
            tools = tools,
            outputs = outputs,
            mnemonic = mnemonic,
            progress_message = progress_message,
            toolchain = BLOOD_TOOLCHAIN_TYPE,
        )

def register_check_and_lint_actions(ctx, *, env_info, staged):
    """Register `BloodCheck` and `BloodLint` actions and return `(check_marker, lint_marker)`.

    Args:
        ctx: Rule context.
        env_info: Struct returned by `resolve_tool_env`.
        staged: Struct returned by `stage_blood_workspace`.

    Returns:
        `(check_marker, lint_marker)` tuple of `File`s.
    """
    check_marker = ctx.actions.declare_file("_blood/{}/check.ok".format(ctx.label.name))
    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = ["check", staged.member_dir],
        outputs = [check_marker],
        marker_file = check_marker,
        mnemonic = "BloodCheck",
        progress_message = "Checking Blood target %{label}",
    )

    lint_marker = ctx.actions.declare_file("_blood/{}/lint.ok".format(ctx.label.name))
    register_blood_action(
        ctx,
        env_info = env_info,
        staged = staged,
        blood_args = ["lint", staged.member_dir],
        outputs = [lint_marker],
        marker_file = lint_marker,
        mnemonic = "BloodLint",
        progress_message = "Linting Blood target %{label}",
    )

    return check_marker, lint_marker

def collect_runfiles(ctx, *, direct_files = []):
    """Build merged runtime runfiles from `data` and `deps`.

    Args:
        ctx: Rule context.
        direct_files: Additional direct `File`s included in runfiles.

    Returns:
        Bazel `runfiles` object.
    """
    transitive_data = []
    transitive_runfiles = []
    blood_collect_data(
        data = ctx.attr.data,
        deps = ctx.attr.deps,
        transitive_data = transitive_data,
        transitive_runfiles = transitive_runfiles,
    )
    return blood_create_runfiles(
        ctx_runfiles = ctx.runfiles,
        direct_data = direct_files,
        transitive_data = transitive_data,
        transitive_runfiles = transitive_runfiles,
    )
