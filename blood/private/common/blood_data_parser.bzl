"""Non-recursive pure-Starlark parser for Blood data files (`package.blood` and `package.lock`).

Blood manifests and lockfiles use a clean, comment-friendly data subset:
- Line comments: `// ...` and `/// ...`
- Strings: `"..."` with standard escapes
- Booleans (`true`, `false`) and unsigned integers (`1`, `1_000`)
- Dot-enum variants (`.Fs`, `.Blood`) and tagged structs (`Package { ... }`, `LockedDep { ... }`)
- Lists (`[...]`) with optional commas/newlines
"""

def _is_ident_start(ch):
    return (ch >= "a" and ch <= "z") or (ch >= "A" and ch <= "Z") or ch == "_"

def _is_ident_char(ch):
    return _is_ident_start(ch) or (ch >= "0" and ch <= "9")

def _is_digit(ch):
    return ch >= "0" and ch <= "9"

def _tokenize(text):
    """Tokenize Blood data text without `while` loops or recursion.

    Returns:
        (err, list[tuple[kind, value]])
    """
    tokens = []
    n = len(text)
    state = "normal"  # normal | comment | string | string_esc | ident | number
    buf = []

    for i in range(n + 1):
        ch = text[i] if i < n else "\n"
        next_ch = text[i + 1] if i + 1 < n else ""

        if state == "comment":
            if ch == "\n":
                state = "normal"
            continue

        if state == "string_esc":
            if ch == "n":
                buf.append("\n")
            elif ch == "r":
                buf.append("\r")
            elif ch == "t":
                buf.append("\t")
            elif ch == '"':
                buf.append('"')
            elif ch == "\\":
                buf.append("\\")
            else:
                buf.append(ch)
            state = "string"
            continue

        if state == "string":
            if ch == "\\":
                state = "string_esc"
            elif ch == '"':
                tokens.append(("STR", "".join(buf)))
                buf = []
                state = "normal"
            elif i == n:
                return "Unterminated string literal in Blood data file.", None
            else:
                buf.append(ch)
            continue

        if state == "ident":
            if _is_ident_char(ch):
                buf.append(ch)
                continue
            word = "".join(buf)
            buf = []
            state = "normal"
            if word == "true":
                tokens.append(("BOOL", True))
            elif word == "false":
                tokens.append(("BOOL", False))
            else:
                tokens.append(("IDENT", word))

            # Fall through to handle current `ch` in normal state.

        if state == "number":
            if _is_digit(ch) or ch == "_":
                if ch != "_":
                    buf.append(ch)
                continue
            tokens.append(("INT", int("".join(buf))))
            buf = []
            state = "normal"
            # Fall through to handle current `ch` in normal state.

        # Normal state
        if ch in (" ", "\t", "\r", "\n"):
            continue
        if ch == "/" and next_ch == "/":
            state = "comment"
            continue
        if ch == '"':
            state = "string"
            buf = []
            continue
        if ch == "{":
            tokens.append(("LBRACE", "{"))
        elif ch == "}":
            tokens.append(("RBRACE", "}"))
        elif ch == "[":
            tokens.append(("LBRACK", "["))
        elif ch == "]":
            tokens.append(("RBRACK", "]"))
        elif ch == ":":
            tokens.append(("COLON", ":"))
        elif ch == ",":
            tokens.append(("COMMA", ","))
        elif ch == ".":
            tokens.append(("DOT", "."))
        elif _is_ident_start(ch):
            state = "ident"
            buf = [ch]
        elif _is_digit(ch):
            state = "number"
            buf = [ch]
        else:
            return "Unexpected character '{}' in Blood data file.".format(ch), None

    return None, tokens

def _attach_value(stack, val):
    """Attach a completed value to the top stack frame."""
    if not stack:
        return "Unexpected value outside root container."
    frame = stack[-1]
    if frame["kind"] == "list":
        frame["items"].append(val)
        return None
    if frame["kind"] == "struct":
        key = frame["pending_key"]
        if key == None:
            return "Expected field name before value inside '{}'.".format(frame["tag"])
        frame["fields"][key] = val
        frame["pending_key"] = None
        frame["expect_colon"] = False
        return None
    return "Internal parser stack error."

def parse_blood_data(text):
    """Parse one Blood data expression (such as `Package { ... }` or `Lock { ... }`).

    Args:
        text: Source text of a Blood data file.

    Returns:
        (err, value): `value` is a dict `{"_tag": str, ...}` for structs, a list
        for `[...]`, a string (`".Fs"` for dot-variants), bool, or int.
    """
    err, tokens = _tokenize(text)
    if err != None:
        return err, None
    if not tokens:
        return "Empty Blood data file.", None

    root_holder = {"kind": "list", "items": []}
    stack = [root_holder]
    n = len(tokens)
    skip_next = False

    for i in range(n):
        if skip_next:
            skip_next = False
            continue

        kind, val = tokens[i]
        next_kind = tokens[i + 1][0] if i + 1 < n else ""
        next_val = tokens[i + 1][1] if i + 1 < n else ""
        next2_kind = tokens[i + 2][0] if i + 2 < n else ""
        top = stack[-1]

        if kind == "COMMA":
            continue

        if top["kind"] == "struct" and top.get("expect_lbrace", False):
            if kind != "LBRACE":
                return "Expected '{{' after '{}'.".format(top["tag"]), None
            top["expect_lbrace"] = False
            continue

        if top["kind"] == "struct" and top["expect_colon"]:
            if kind != "COLON":
                return "Expected ':' after field '{}' in '{}'.".format(top["pending_key"], top["tag"]), None
            top["expect_colon"] = False
            continue

        # Inside a struct expecting a field name (or closing brace).
        if top["kind"] == "struct" and top["pending_key"] == None:
            if kind == "RBRACE":
                done = stack.pop()
                obj = {"_tag": done["tag"]}
                obj.update(done["fields"])
                aerr = _attach_value(stack, obj)
                if aerr != None:
                    return aerr, None
                continue
            if kind == "IDENT":
                top["pending_key"] = val
                top["expect_colon"] = True
                continue
            return "Expected field name or '}}' in '{}', got '{}'.".format(top["tag"], val), None

        # Expecting a value (or ']' if inside a list).
        if kind == "RBRACK":
            if top["kind"] != "list" or len(stack) == 1:
                return "Unexpected ']' in Blood data file.", None
            done = stack.pop()
            aerr = _attach_value(stack, done["items"])
            if aerr != None:
                return aerr, None
            continue

        if kind == "LBRACK":
            stack.append({"kind": "list", "items": []})
            continue

        if kind == "IDENT" and next_kind == "LBRACE":
            stack.append({
                "kind": "struct",
                "tag": val,
                "fields": {},
                "pending_key": None,
                "expect_colon": False,
            })
            skip_next = True
            continue

        if kind == "DOT" and next_kind == "IDENT":
            if next2_kind == "LBRACE":
                stack.append({
                    "kind": "struct",
                    "tag": "." + next_val,
                    "fields": {},
                    "pending_key": None,
                    "expect_colon": False,
                })

                # Consume `.`, `IDENT`, and `{` — use a two-step skip via a marker frame?
                # Simpler: mark expecting LBRACE on the struct frame!
                stack[-1]["expect_lbrace"] = True
                skip_next = True
                continue
            aerr = _attach_value(stack, "." + next_val)
            if aerr != None:
                return aerr, None
            skip_next = True
            continue

        if kind in ("STR", "INT", "BOOL"):
            aerr = _attach_value(stack, val)
            if aerr != None:
                return aerr, None
            continue

        return "Unexpected token '{}' ({}) in Blood data file.".format(val, kind), None

    if len(stack) != 1:
        return "Unclosed container in Blood data file.", None
    if len(root_holder["items"]) != 1:
        return "Expected exactly one top-level expression in Blood data file, got {}.".format(len(root_holder["items"])), None
    return None, root_holder["items"][0]

def _strip_dot(s):
    return s[1:] if type(s) == "string" and s.startswith(".") else s

def _parse_link_block(block):
    if type(block) != "dict":
        block = {}
    return struct(
        c_sources = list(block.get("c_sources", [])),
        include_dirs = list(block.get("include_dirs", [])),
        c_flags = list(block.get("c_flags", [])),
        libs = list(block.get("libs", [])),
        lib_dirs = list(block.get("lib_dirs", [])),
        frameworks = list(block.get("frameworks", [])),
        ld_flags = list(block.get("ld_flags", [])),
    )

def _link_block_is_empty(link):
    return not (
        link.c_sources or
        link.include_dirs or
        link.c_flags or
        link.libs or
        link.lib_dirs or
        link.frameworks or
        link.ld_flags
    )

def parse_package_manifest(text):
    """Parse a `package.blood` file into a normalized struct.

    Args:
        text: Source text of `package.blood`.

    Returns:
        (err, struct(name, src, entry, caps, deps, ffi_symbols, allow_libc, c_sources,
                     include_dirs, c_flags, libs, lib_dirs, frameworks, ld_flags, os_links))
    """
    err, root = parse_blood_data(text)
    if err != None:
        return err, None
    if type(root) != "dict" or root.get("_tag") != "Package":
        return "Expected top-level `Package { ... }` in package.blood.", None

    name = root.get("name", "")
    if not name or type(name) != "string":
        return "Missing string `name` in package.blood.", None

    src = root.get("src", "")
    if src == ".":
        src = ""

    raw_caps = root.get("caps", None)
    caps = [_strip_dot(c) for c in raw_caps] if raw_caps != None else None

    deps = []
    for dep in root.get("deps", []):
        if type(dep) != "dict" or dep.get("_tag") != "Dep":
            continue
        dname = dep.get("name", "")
        if dname:
            deps.append(struct(
                name = dname,
                caps = [_strip_dot(c) for c in dep.get("caps", [])],
                allow_ffi = bool(dep.get("allow_ffi", False)),
            ))

    ffi = root.get("ffi", None)
    ffi_symbols = []
    allow_libc = False
    common = _parse_link_block({})
    linux = _parse_link_block({})
    macos = _parse_link_block({})
    windows = _parse_link_block({})
    if type(ffi) == "dict":
        ffi_symbols = list(ffi.get("symbols", []))
        common = _parse_link_block(ffi.get("common", {}))
        linux = _parse_link_block(ffi.get("linux", {}))
        macos = _parse_link_block(ffi.get("macos", {}))
        windows = _parse_link_block(ffi.get("windows", {}))
        if (
            not ffi_symbols and
            _link_block_is_empty(common) and
            _link_block_is_empty(linux) and
            _link_block_is_empty(macos) and
            _link_block_is_empty(windows)
        ):
            allow_libc = True

    return None, struct(
        name = name,
        src = src,
        entry = root.get("entry", ""),
        caps = caps,
        deps = deps,
        ffi_symbols = ffi_symbols,
        allow_libc = allow_libc,
        c_sources = common.c_sources,
        include_dirs = common.include_dirs,
        c_flags = common.c_flags,
        libs = common.libs,
        lib_dirs = common.lib_dirs,
        frameworks = common.frameworks,
        ld_flags = common.ld_flags,
        os_links = struct(
            linux = linux,
            macos = macos,
            windows = windows,
        ),
    )

def parse_package_lock(text):
    """Parse a Blood `package.lock` file into normalized `LockedDep` records.

    Args:
        text: Source text of `package.lock`.

    Returns:
        (err, struct(schema_version, deps))
    """
    err, root = parse_blood_data(text)
    if err != None:
        return err, None
    if type(root) != "dict" or root.get("_tag") != "Lock":
        return "Expected top-level `Lock { ... }` in package.lock.", None

    schema_version = root.get("schema_version", 1)
    if schema_version != 1:
        return "Unsupported package.lock schema_version {} (expected 1).".format(schema_version), None

    deps = []
    for item in root.get("deps", []):
        if type(item) != "dict" or item.get("_tag") != "LockedDep":
            return "Expected `LockedDep { ... }` entry inside Lock.deps.", None
        dname = item.get("name", "")
        if not dname:
            return "LockedDep missing required `name` field.", None
        commit = item.get("commit", "")
        rev = item.get("rev", "") or commit
        if not rev:
            return "LockedDep '{}' missing both `rev` and `commit`.".format(dname), None
        deps.append(struct(
            name = dname,
            url = item.get("url", ""),
            version = item.get("version", ""),
            ref = item.get("ref", ""),
            rev = rev,
            commit = commit,
            hash = item.get("hash", ""),
            path = item.get("path", ""),
            deps = list(item.get("deps", [])),
            test_only = bool(item.get("test_only", False)),
            caps = [_strip_dot(c) for c in item.get("caps", [])],
            allow_ffi = bool(item.get("allow_ffi", False)),
            allow_callbacks = list(item.get("allow_callbacks", [])),
        ))

    return None, struct(
        schema_version = schema_version,
        deps = deps,
    )
