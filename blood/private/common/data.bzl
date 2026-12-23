"""Runtime data and runfiles collection helpers."""

def blood_collect_data(*, data, deps, transitive_data, transitive_runfiles):
    """Collect runtime data files and transitive runfiles from `data` and `deps`.

    Args:
        data: list[Target], targets from the `data` attribute.
        deps: list[Target], targets from the `deps` attribute.
        transitive_data: list[depset[File]], mutable list appended with data outputs.
        transitive_runfiles: list[runfiles], mutable list appended with transitive runfiles.
    """
    for item in data:
        transitive_data.append(item[DefaultInfo].files)
        transitive_runfiles.append(item[DefaultInfo].default_runfiles)

    for dep in deps:
        transitive_runfiles.append(dep[DefaultInfo].default_runfiles)

def blood_create_runfiles(*, ctx_runfiles, direct_data, transitive_data, transitive_runfiles):
    """Build a merged Bazel `runfiles` object."""
    return ctx_runfiles(
        files = direct_data,
        transitive_files = depset(transitive = transitive_data),
    ).merge_all(transitive_runfiles)
