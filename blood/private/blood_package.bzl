"""Bazel 9 symbolic macro `blood_package` bundling library, test, and lint targets."""

load("//blood/private:blood_library.bzl", "blood_library")
load("//blood/private:blood_lint_test.bzl", "blood_lint_test")
load("//blood/private:blood_test.bzl", "blood_test")
load("//blood/private/common:manifest.bzl", "UNCONSTRAINED_CAPS")

DOC = """\
Symbolic macro defining a Blood library together with its companion test and lint targets.

Expands to:
- `<name>`: `blood_library` target with `visibility`.
- `<name>_test`: `blood_test(lib = ":<name>", srcs = test_srcs, deps = test_deps, ...)` when `with_test = True`.
- `<name>_lint_test`: `blood_lint_test(target = ":<name>")` when `with_lint = True`.

**EXAMPLE**

```bzl
load("@rules_blood//blood:defs.bzl", "blood_package")

blood_package(
    name = "math",
    srcs = ["math.blood"],
    test_srcs = ["math_tests.blood"],
)
```
"""

def _blood_package_impl(
        name,
        visibility,
        srcs,
        package_name,
        src_root,
        manifest,
        deps,
        dep_caps,
        caps,
        ffi_symbols,
        allow_libc,
        c_srcs,
        c_hdrs,
        c_flags,
        include_dirs,
        libs,
        lib_dirs,
        frameworks,
        ld_flags,
        extra_srcs,
        data,
        with_test,
        test_srcs,
        test_deps,
        test_caps,
        test_data,
        test_engine,
        test_size,
        with_lint):
    lib_kwargs = dict(
        name = name,
        srcs = srcs,
        package_name = package_name,
        src_root = src_root,
        deps = deps,
        dep_caps = dep_caps,
        caps = caps,
        ffi_symbols = ffi_symbols,
        allow_libc = allow_libc,
        c_srcs = c_srcs,
        c_hdrs = c_hdrs,
        c_flags = c_flags,
        include_dirs = include_dirs,
        libs = libs,
        lib_dirs = lib_dirs,
        frameworks = frameworks,
        ld_flags = ld_flags,
        extra_srcs = extra_srcs,
        data = data,
        visibility = visibility,
    )
    if manifest != None:
        lib_kwargs["manifest"] = manifest

    blood_library(**lib_kwargs)

    if with_test:
        blood_test(
            name = name + "_test",
            size = test_size,
            lib = ":" + name,
            srcs = test_srcs,
            deps = test_deps,
            test_caps = test_caps,
            data = test_data,
            engine = test_engine,
            visibility = visibility,
        )

    if with_lint:
        blood_lint_test(
            name = name + "_lint_test",
            size = "small",
            target = ":" + name,
            visibility = visibility,
        )

blood_package = macro(
    implementation = _blood_package_impl,
    attrs = {
        "srcs": attr.label_list(
            doc = "Blood (`.blood`) library source files.",
            allow_files = [".blood"],
            mandatory = True,
        ),
        "package_name": attr.string(
            doc = "Blood package name (defaults to `name`).",
            default = "",
        ),
        "src_root": attr.string(
            doc = "Optional package-relative source subdirectory.",
            default = "",
        ),
        "manifest": attr.label(
            doc = "Optional explicit `package.blood` manifest.",
            allow_single_file = [".blood"],
            configurable = False,
        ),
        "deps": attr.label_list(
            doc = "Blood or C/C++ library dependencies.",
            default = [],
        ),
        "dep_caps": attr.label_keyed_string_dict(
            doc = "Optional comma-separated Blood capability grants per dependency.",
            default = {},
        ),
        "caps": attr.string_list(
            doc = "Allowed Blood capabilities for the library.",
            default = UNCONSTRAINED_CAPS,
        ),
        "ffi_symbols": attr.string_list(default = []),
        "allow_libc": attr.bool(default = False),
        "c_srcs": attr.label_list(allow_files = True, default = []),
        "c_hdrs": attr.label_list(allow_files = True, default = []),
        "c_flags": attr.string_list(default = []),
        "include_dirs": attr.string_list(default = []),
        "libs": attr.string_list(default = []),
        "lib_dirs": attr.string_list(default = []),
        "frameworks": attr.string_list(default = []),
        "ld_flags": attr.string_list(default = []),
        "extra_srcs": attr.label_list(allow_files = True, default = []),
        "data": attr.label_list(allow_files = True, default = []),
        "with_test": attr.bool(
            doc = "Emit a companion `<name>_test` `blood_test` target.",
            default = True,
            configurable = False,
        ),
        "test_srcs": attr.label_list(
            doc = "Additional test-only `.blood` files for `<name>_test`.",
            allow_files = [".blood"],
            default = [],
        ),
        "test_deps": attr.label_list(
            doc = "Additional test-only dependencies for `<name>_test`.",
            default = [],
        ),
        "test_caps": attr.string_list(
            doc = "Additional capabilities granted during tests.",
            default = UNCONSTRAINED_CAPS,
        ),
        "test_data": attr.label_list(
            doc = "Runtime data files for `<name>_test`.",
            allow_files = True,
            default = [],
        ),
        "test_engine": attr.string(
            doc = "Blood test execution engine (`auto`, `vm`, or `native`).",
            default = "auto",
            values = ["auto", "vm", "native"],
        ),
        "test_size": attr.string(
            doc = "Bazel test size (`small`, `medium`, `large`, `enormous`) for `<name>_test`.",
            default = "small",
            values = ["small", "medium", "large", "enormous"],
            configurable = False,
        ),
        "with_lint": attr.bool(
            doc = "Emit a companion `<name>_lint_test` `blood_lint_test` target.",
            default = True,
            configurable = False,
        ),
    },
    doc = DOC,
)
