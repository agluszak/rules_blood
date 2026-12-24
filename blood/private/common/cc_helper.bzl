"""C/C++ toolchain and `CcInfo` interoperability helpers for Bazel 9 (`rules_cc`)."""

load("@rules_cc//cc:action_names.bzl", "ACTION_NAMES")
load("@rules_cc//cc:find_cc_toolchain.bzl", "CC_TOOLCHAIN_TYPE", _find_rules_cc_toolchain = "find_cc_toolchain")
load("@rules_cc//cc/common:cc_common.bzl", "cc_common")
load("@rules_cc//cc/common:cc_info.bzl", "CcInfo")

def find_cc_toolchain(ctx, *, mandatory = False, features = [], disabled_features = []):
    """Locate the C/C++ toolchain and build its feature configuration.

    Args:
        ctx: Rule context.
        mandatory: bool, whether failing to resolve a C++ toolchain is an error.
        features: list[str], extra requested features.
        disabled_features: list[str], extra disabled features.

    Returns:
        tuple[CcToolchainInfo | None, FeatureConfiguration | None]
    """
    cc_toolchain = _find_rules_cc_toolchain(ctx, mandatory = mandatory)
    if cc_toolchain == None:
        return None, None

    feature_configuration = cc_common.configure_features(
        ctx = ctx,
        cc_toolchain = cc_toolchain,
        requested_features = ctx.features + features,
        unsupported_features = ctx.disabled_features + disabled_features,
    )
    return cc_toolchain, feature_configuration

def _strip_exe(name):
    return name[:-4] if name.lower().endswith(".exe") else name

def _basename(path):
    return path.rpartition("/")[-1]

def _is_clang_basename(name):
    lower = _strip_exe(name.lower())
    if lower == "clang-cl":
        # Accepts MSVC options rather than the GNU ones Blood passes.
        return False
    return (
        lower == "clang" or
        lower.startswith("clang-") or
        lower.startswith("clang++") or
        lower.endswith("-clang") or
        lower.endswith("-clang++") or
        "-clang-" in lower
    )

def gnu_clang_path(path):
    """Map the path of `clang-cl` to the `clang` driver that LLVM installs beside it.

    Args:
        path: str, C compiler path.

    Returns:
        The path of `clang` if `path` names `clang-cl`, else `path`.
    """
    head, sep, name = path.replace("\\", "/").rpartition("/")
    if _strip_exe(name.lower()) != "clang-cl":
        return path
    return head + sep + "clang" + name[len("clang-cl"):]

def resolve_clang_from_cc_toolchain(cc_toolchain, feature_configuration, *, target_os = ""):
    """Inspect a Bazel `cc_toolchain` for Clang and sibling LLD/wasm-ld tools.

    Blood's compiler checks the basename of `BLOOD_CC` to identify Clang drivers
    and requires Clang 16+. When a Bazel `cc_toolchain` provides Clang (such as
    a hermetic LLVM toolchain), we also inspect its files for sibling `ld.lld`
    and `wasm-ld` binaries so ThinLTO and WebAssembly links stay version-matched.

    Args:
        cc_toolchain: Optional `CcToolchainInfo` provider.
        feature_configuration: Optional C++ `FeatureConfiguration`.
        target_os: Target OS; Windows links use the `lld-link` that Clang finds, not `ld.lld`.

    Returns:
        `struct(cc_path, ld_path, wasm_ld_path, tool_files)`.
    """
    empty = struct(
        cc_path = None,
        ld_path = None,
        wasm_ld_path = None,
        tool_files = depset(),
    )
    if cc_toolchain == None or feature_configuration == None:
        return empty
    if "clang" not in cc_toolchain.compiler.lower():
        return empty

    c_compiler = cc_common.get_tool_for_action(
        feature_configuration = feature_configuration,
        action_name = ACTION_NAMES.c_compile,
    )
    c_compiler = gnu_clang_path(c_compiler or "")
    if not c_compiler or not _is_clang_basename(_basename(c_compiler)):
        return empty

    bin_dir = c_compiler.rpartition("/")[0]
    ld_path = None
    wasm_ld_path = None
    if bin_dir:
        for f in cc_toolchain.all_files.to_list():
            if f.dirname != bin_dir:
                continue
            if f.basename in ("ld.lld", "ld.lld.exe") and ld_path == None and target_os != "windows":
                ld_path = f.path
            elif f.basename in ("wasm-ld", "wasm-ld.exe") and wasm_ld_path == None:
                wasm_ld_path = f.path

    return struct(
        cc_path = c_compiler,
        ld_path = ld_path,
        wasm_ld_path = wasm_ld_path,
        tool_files = cc_toolchain.all_files,
    )

def _sanitize_confined_rel(path):
    """Normalize a Bazel short/include path into a Blood-confined relative path."""
    p = path.strip()
    if not p or p == ".":
        return ""
    if p.startswith("../"):
        p = p[3:]
    elif p.startswith("external/"):
        p = p[len("external/"):]
    if p.startswith("/") or ".." in p.split("/"):
        return ""

    # Blood's pkg_link_ok forbids ':', '@', '$', and whitespace in Link paths.
    clean = []
    for i in range(len(p)):
        ch = p[i]
        if ch in (":", "@", "$", "+", " ", "\t"):
            clean.append("_")
        else:
            clean.append(ch)
    return "".join(clean).strip("/")

def _strip_bazel_out_prefix(inc_path):
    """Strip bazel-out/<cfg>/{bin,genfiles}/ prefix from compilation_context include paths."""
    if not inc_path.startswith("bazel-out/"):
        return inc_path
    parts = inc_path.split("/", 3)
    if len(parts) == 4 and parts[2] in ("bin", "genfiles"):
        return parts[3]
    if len(parts) == 3 and parts[2] in ("bin", "genfiles"):
        return ""
    return inc_path

def extract_cdeps_from_cc_infos(cc_infos):
    """Extract ordered native archive files, headers, defines, and link flags from `CcInfo`s.

    Args:
        cc_infos: List of `CcInfo` providers from C/C++ dependencies.

    Returns:
        struct(
            archive_entries = list[struct(file, lib_name, staged_rel_path)],
            header_entries = list[struct(file, staged_rel_path)],
            include_dirs = list[str],
            c_flags = list[str],
            libs = list[str],
            frameworks = list[str],
            ld_flags = list[str],
            input_files = depset[File],
            header_input_files = depset[File],
        )
    """
    if not cc_infos:
        return struct(
            archive_entries = [],
            header_entries = [],
            include_dirs = [],
            c_flags = [],
            libs = [],
            frameworks = [],
            ld_flags = [],
            input_files = depset(),
            header_input_files = depset(),
        )

    merged = cc_common.merge_cc_infos(cc_infos = cc_infos)
    archive_entries = []
    seen_files = {}
    libs = []
    seen_libs = {}
    frameworks = []
    seen_frameworks = {}
    ld_flags = []
    seen_ld_flags = {}
    input_files = []

    for linker_input in merged.linking_context.linker_inputs.to_list():
        for lib in linker_input.libraries:
            # Prefer PIC static archives for broad compatibility (exe, cdylib, staticlib).
            archive = lib.pic_static_library or lib.static_library
            if archive != None and archive.path not in seen_files:
                seen_files[archive.path] = True
                idx = len(archive_entries)
                lib_name = "bazel_cdep_{}".format(idx)
                archive_entries.append(struct(
                    file = archive,
                    lib_name = lib_name,
                    staged_rel_path = "_bazel_cdeps/lib{}.a".format(lib_name),
                ))
                input_files.append(archive)

        flags = linker_input.user_link_flags
        skip_next = False
        for i in range(len(flags)):
            if skip_next:
                skip_next = False
                continue
            flag = flags[i]
            if flag == "-pthread":
                if flag not in seen_ld_flags:
                    seen_ld_flags[flag] = True
                    ld_flags.append(flag)
            elif flag.startswith("-l") and len(flag) > 2:
                lname = flag[2:]
                if lname not in seen_libs:
                    seen_libs[lname] = True
                    libs.append(lname)
            elif flag == "-framework" and i + 1 < len(flags):
                fname = flags[i + 1]
                if fname not in seen_frameworks:
                    seen_frameworks[fname] = True
                    frameworks.append(fname)
                skip_next = True
            elif flag in ("--export-memory", "--allow-undefined"):
                if flag not in seen_ld_flags:
                    seen_ld_flags[flag] = True
                    ld_flags.append(flag)

    header_entries = []
    seen_headers = {}
    header_files = []
    include_dirs = []
    seen_inc_dirs = {}
    c_flags = []
    seen_c_flags = {}

    comp = merged.compilation_context
    for hdr in comp.headers.to_list():
        if hdr.is_directory:
            continue
        rel = _sanitize_confined_rel(hdr.short_path)
        if not rel or rel in seen_headers:
            continue
        seen_headers[rel] = True
        header_entries.append(struct(
            file = hdr,
            staged_rel_path = "_bazel_cdeps/inc/{}".format(rel),
        ))
        header_files.append(hdr)

    if header_entries:
        include_dirs.append("_bazel_cdeps/inc")
        seen_inc_dirs["_bazel_cdeps/inc"] = True
        raw_incs = (
            comp.includes.to_list() +
            comp.quote_includes.to_list() +
            comp.system_includes.to_list()
        )
        for raw_inc in raw_incs:
            stripped = _strip_bazel_out_prefix(raw_inc)
            rel_inc = _sanitize_confined_rel(stripped)
            if not rel_inc:
                continue
            full_inc = "_bazel_cdeps/inc/{}".format(rel_inc)
            if full_inc not in seen_inc_dirs:
                seen_inc_dirs[full_inc] = True
                include_dirs.append(full_inc)

    for define in comp.defines.to_list():
        flag = "-D" + define
        if flag not in seen_c_flags:
            seen_c_flags[flag] = True
            c_flags.append(flag)

    return struct(
        archive_entries = archive_entries,
        header_entries = header_entries,
        include_dirs = include_dirs,
        c_flags = c_flags,
        libs = libs,
        frameworks = frameworks,
        ld_flags = ld_flags,
        input_files = depset(direct = input_files),
        header_input_files = depset(direct = header_files),
    )

def create_blood_cc_info(
        ctx,
        cc_toolchain,
        feature_configuration,
        *,
        static_library = None,
        dynamic_library = None,
        header = None,
        transitive_cc_infos = []):
    """Construct a `CcInfo` exposing a Blood static or shared library (and optional header) to C/C++ targets.

    Args:
        ctx: Rule context.
        cc_toolchain: Optional `CcToolchainInfo`.
        feature_configuration: Optional C++ `FeatureConfiguration`.
        static_library: Optional `.a` `File`.
        dynamic_library: Optional `.so`/`.dylib`/`.dll` `File`.
        header: Optional generated C11 `.h` `File`.
        transitive_cc_infos: Transitive `CcInfo` providers to merge.

    Returns:
        Merged `CcInfo` provider, or `None` if no C++ toolchain is available.
    """
    if cc_toolchain == None or feature_configuration == None:
        return None

    lib_to_link = cc_common.create_library_to_link(
        actions = ctx.actions,
        feature_configuration = feature_configuration,
        cc_toolchain = cc_toolchain,
        static_library = static_library,
        dynamic_library = dynamic_library,
    )
    linker_input = cc_common.create_linker_input(
        owner = ctx.label,
        libraries = depset([lib_to_link]),
    )
    linking_context = cc_common.create_linking_context(
        linker_inputs = depset([linker_input]),
    )

    if header != None:
        compilation_context = cc_common.create_compilation_context(
            headers = depset([header]),
            includes = depset([header.dirname]),
        )
    else:
        compilation_context = cc_common.create_compilation_context()

    direct = CcInfo(
        compilation_context = compilation_context,
        linking_context = linking_context,
    )
    return cc_common.merge_cc_infos(
        direct_cc_infos = [direct],
        cc_infos = transitive_cc_infos,
    )

cc_helper = struct(
    CC_TOOLCHAIN_TYPE = CC_TOOLCHAIN_TYPE,
    create_blood_cc_info = create_blood_cc_info,
    extract_cdeps_from_cc_infos = extract_cdeps_from_cc_infos,
    find_cc_toolchain = find_cc_toolchain,
    gnu_clang_path = gnu_clang_path,
    resolve_clang_from_cc_toolchain = resolve_clang_from_cc_toolchain,
)
