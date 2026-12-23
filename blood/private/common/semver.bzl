"""Pure Starlark semantic version parsing and sorting utilities."""

def _is_digits(s):
    if not s:
        return False
    for i in range(len(s)):
        if s[i] < "0" or s[i] > "9":
            return False
    return True

def _parse_semver(version):
    """Parse a semantic version string `X.Y.Z[-prerelease][+build]`.

    Returns:
        struct(major, minor, patch, prerelease, build) or None if invalid.
    """
    if not version:
        return None
    if version.startswith("v"):
        return None

    core_and_pre, _, build = version.partition("+")
    core, has_pre, pre = core_and_pre.partition("-")
    if has_pre and not pre:
        return None

    parts = core.split(".")
    if len(parts) != 3:
        return None

    nums = []
    for p in parts:
        if not _is_digits(p):
            return None
        if len(p) > 1 and p.startswith("0"):
            return None
        nums.append(int(p))

    pre_parts = tuple([
        (0, int(seg)) if _is_digits(seg) else (1, seg)
        for seg in pre.split(".")
    ]) if has_pre else ()

    return struct(
        major = nums[0],
        minor = nums[1],
        patch = nums[2],
        prerelease = pre_parts,
        has_prerelease = has_pre,
        build = build,
    )

def _is_valid(version):
    return _parse_semver(version) != None

def _sort_key(version):
    parsed = _parse_semver(version)
    if parsed == None:
        fail("Invalid semantic version: '{}'".format(version))

    # Releases sort higher than pre-releases for the same X.Y.Z.
    return (
        parsed.major,
        parsed.minor,
        parsed.patch,
        0 if parsed.has_prerelease else 1,
        parsed.prerelease,
    )

def _sorted(versions, reverse = False):
    return sorted(versions, key = _sort_key, reverse = reverse)

semver = struct(
    is_valid = _is_valid,
    parse = _parse_semver,
    sorted = _sorted,
)
