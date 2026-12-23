"""Generators and validators for `package.blood` and `workspace.blood` manifests."""

VALID_CAPS = (
    "Fs",
    "Net",
    "Process",
    "Env",
    "Stdio",
    "Tty",
    "Clock",
    "Random",
    "Db",
    "Scheduler",
)

# Sentinel default for `caps` attributes so omitting `caps` (derived from `needs`)
# is distinct from `caps = []` (pure / zero capabilities).
UNCONSTRAINED_CAPS = ["*"]

def _quote(s):
    """Quote a string literal for Blood data manifests."""
    escaped = s.replace("\\", "\\\\").replace('"', '\\"').replace("\n", "\\n").replace("\r", "\\r").replace("\t", "\\t")
    return '"' + escaped + '"'

def _format_str_list(items):
    return "[" + ", ".join([_quote(x) for x in items]) + "]"

def _format_caps_list(caps):
    return "[" + ", ".join(["." + c for c in caps]) + "]"

def validate_caps(caps, attr_name = "caps"):
    """Validate and normalize a capability list attribute.

    Args:
        caps: List of capability strings, `UNCONSTRAINED_CAPS`, or `None`.
        attr_name: Attribute name used in error diagnostics.

    Returns:
        (err, normalized_caps): `normalized_caps` is `None` if unconstrained
        (`UNCONSTRAINED_CAPS`), or a deduplicated `list[str]` of valid cap names.
    """
    if caps == None or caps == UNCONSTRAINED_CAPS:
        return None, None
    if "*" in caps:
        return "{}: '*' cannot be combined with explicit capability names.".format(attr_name), None

    out = []
    seen = {}
    for raw in caps:
        cap = raw[1:] if raw.startswith(".") else raw
        if cap not in VALID_CAPS:
            return "{}: unknown Blood capability '{}'; expected one of {}.".format(
                attr_name,
                raw,
                ", ".join(VALID_CAPS),
            ), None
        if cap not in seen:
            seen[cap] = True
            out.append(cap)
    return None, out

def parse_dep_caps(raw):
    """Parse a comma-separated capability specification string (e.g. `'Fs,Net'`).

    Args:
        raw: Comma-separated capability names string.

    Returns:
        (err, list[str])
    """
    if not raw or not raw.strip():
        return None, []
    parts = [p.strip() for p in raw.split(",") if p.strip()]
    err, normalized = validate_caps(parts, attr_name = "dep_caps")
    if err != None:
        return err, None
    return None, normalized

def render_workspace_manifest(member_dirs):
    """Render a `workspace.blood` manifest listing all staged member directories."""
    lines = [
        "Workspace {",
        "    members: " + _format_str_list(member_dirs),
        "}",
        "",
    ]
    return "\n".join(lines)

def render_package_manifest(
        *,
        name,
        entry = "",
        src_root = "",
        caps = None,
        test_caps = None,
        deps = [],
        test_deps = [],
        ffi_symbols = [],
        allow_libc = False,
        c_sources = [],
        include_dirs = [],
        c_flags = [],
        libs = [],
        lib_dirs = [],
        frameworks = [],
        ld_flags = []):
    """Render a `package.blood` manifest in canonical Blood manifest syntax.

    Args:
        name: Blood package name.
        entry: Optional qualified entry function (`pkg.main`).
        src_root: Optional package-relative source directory.
        caps: Optional list of allowed capability names (`None` omits `caps`).
        test_caps: Optional list of test-only capabilities.
        deps: Sequence of `Dep` structs.
        test_deps: Sequence of test-only `Dep` structs.
        ffi_symbols: Sequence of allowed FFI symbol names or globs.
        allow_libc: Whether to emit an `Ffi {}` block for `std.os.Libc`.
        c_sources: Package-relative C source paths.
        include_dirs: Package-relative C include directories.
        c_flags: C compiler flags.
        libs: Native library names (without `-l`).
        lib_dirs: Package-relative library search directories.
        frameworks: Apple framework names.
        ld_flags: Additional linker flags.

    Returns:
        Rendered `package.blood` file contents as a string.
    """
    lines = [
        "Package {",
        "    name: " + _quote(name),
    ]

    if src_root:
        lines.append("    src: " + _quote(src_root))

    if entry:
        lines.append("    entry: " + _quote(entry))

    if caps != None:
        lines.append("    caps: " + _format_caps_list(caps))

    if test_caps != None:
        lines.append("    test_caps: " + _format_caps_list(test_caps))

    has_link = bool(c_sources or include_dirs or c_flags or libs or lib_dirs or frameworks or ld_flags)
    if ffi_symbols or allow_libc or has_link:
        ffi_fields = []
        if ffi_symbols:
            ffi_fields.append("        symbols: " + _format_str_list(ffi_symbols))
        if has_link:
            link_parts = []
            if c_sources:
                link_parts.append("c_sources: " + _format_str_list(c_sources))
            if include_dirs:
                link_parts.append("include_dirs: " + _format_str_list(include_dirs))
            if c_flags:
                link_parts.append("c_flags: " + _format_str_list(c_flags))
            if libs:
                link_parts.append("libs: " + _format_str_list(libs))
            if lib_dirs:
                link_parts.append("lib_dirs: " + _format_str_list(lib_dirs))
            if frameworks:
                link_parts.append("frameworks: " + _format_str_list(frameworks))
            if ld_flags:
                link_parts.append("ld_flags: " + _format_str_list(ld_flags))
            ffi_fields.append("        common: Link { " + ", ".join(link_parts) + " }")

        if ffi_fields:
            lines.append("    ffi: Ffi {")
            lines.extend(ffi_fields)
            lines.append("    }")
        else:
            lines.append("    ffi: Ffi {}")

    if deps:
        lines.append("    deps: [")
        for dep in deps:
            parts = ["name: " + _quote(dep.name)]
            if dep.caps:
                parts.append("caps: " + _format_caps_list(dep.caps))
            if dep.allow_ffi:
                parts.append("allow_ffi: true")
            if dep.allow_callbacks:
                parts.append("allow_callbacks: " + _format_str_list(dep.allow_callbacks))
            lines.append("        Dep { " + ", ".join(parts) + " }")
        lines.append("    ]")

    if test_deps:
        lines.append("    test_deps: [")
        for dep in test_deps:
            parts = ["name: " + _quote(dep.name)]
            if dep.caps:
                parts.append("caps: " + _format_caps_list(dep.caps))
            if dep.allow_ffi:
                parts.append("allow_ffi: true")
            if dep.allow_callbacks:
                parts.append("allow_callbacks: " + _format_str_list(dep.allow_callbacks))
            lines.append("        Dep { " + ", ".join(parts) + " }")
        lines.append("    ]")

    lines.append("}")
    lines.append("")
    return "\n".join(lines)
