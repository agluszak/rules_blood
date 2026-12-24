"""Label escaping, runfiles paths, and Blood package name validation."""

_ALLOWED_START = "abcdefghijklmnopqrstuvwxyzABCDEFGHIJKLMNOPQRSTUVWXYZ_"
_ALLOWED_REST = _ALLOWED_START + "0123456789-"

def escape_label(label):
    """Return a filesystem-safe identifier derived from a Bazel Label.

    Args:
        label: Bazel `Label` or string representation.

    Returns:
        Alphanumeric + underscore string.
    """
    raw = str(label)
    out = []
    for i in range(len(raw)):
        ch = raw[i]
        if ch.isalnum() or ch == "_":
            out.append(ch)
        else:
            out.append("_")
    return "".join(out)

def validate_package_name(name):
    """Validate a Blood package name according to `package.blood` rules.

    Blood package names are 1..128 ASCII characters made of dot-separated
    segments, where each segment starts with an ASCII letter or `_` and
    continues with ASCII letters, digits, `_`, or `-`.

    Args:
        name: str, proposed Blood package name.

    Returns:
        str | None: Error message if invalid, or `None` if valid.
    """
    if not name:
        return "Blood package name must not be empty."
    if len(name) > 128:
        return "Blood package name '{}' exceeds 128 characters.".format(name)
    for seg in name.split("."):
        if not seg:
            return "Blood package name '{}' has an empty dot-separated segment.".format(name)
        if seg[0] not in _ALLOWED_START:
            return "Blood package name '{}' segment '{}' must start with an ASCII letter or '_'.".format(name, seg)
        for i in range(1, len(seg)):
            if seg[i] not in _ALLOWED_REST:
                return "Blood package name '{}' contains unsupported character '{}'.".format(name, seg[i])
    return None

def package_dir_name(pkg_name):
    """Return a deterministic workspace subdirectory name for a Blood package."""
    return pkg_name.replace(".", "__").replace("-", "_")

def rlocation_path(workspace_name, file):
    """Compute a Bazel runfiles-relative path for `file`.

    Args:
        workspace_name: Current workspace name (`ctx.workspace_name`).
        file: Bazel `File`.

    Returns:
        Runfiles-relative path string.
    """
    short = file.short_path
    if short.startswith("../"):
        return short[3:]
    return workspace_name + "/" + short

def is_absolute_path(path):
    """Whether `path` is absolute on a POSIX or Windows host.

    Args:
        path: str, the path.

    Returns:
        bool
    """
    return (
        path.startswith("/") or
        path.startswith("\\\\") or
        (len(path) >= 3 and path[1] == ":" and path[2] in ("/", "\\"))
    )

def execroot_to_runfiles_path(workspace_name, path):
    """Convert an execroot-relative path to a runfiles path, keeping absolute ones.

    Args:
        workspace_name: Current workspace name (`ctx.workspace_name`).
        path: str, execroot-relative or absolute path, or empty.

    Returns:
        Runfiles-relative or absolute path string.
    """
    if not path or is_absolute_path(path):
        return path
    if path.startswith("external/"):
        return path[len("external/"):]
    return workspace_name + "/" + path

def package_relative_path(file, bazel_package):
    """Compute a clean package-relative path for staging `file` inside a Blood package.

    Ensures the returned path never starts with `/` or contains `..` segments
    so it satisfies Blood's `pkg_link_confined` and regular checkout rules.

    Args:
        file: Bazel `File` to stage.
        bazel_package: Owning Bazel package path (`label.package`).

    Returns:
        Package-relative path string.
    """
    short = file.short_path
    if short.startswith("../"):
        # File comes from an external repository; keep a clean relative path
        # stripped of leading `../<repo>/`.
        parts = short[3:].split("/", 1)
        return parts[1] if len(parts) == 2 else file.basename

    if bazel_package:
        prefix = bazel_package + "/"
        if short.startswith(prefix):
            return short[len(prefix):]

    return short
