"""Supported execution platforms for prebuilt Blood toolchains."""

def _platform(os, cpu, *, archive_ext = ".tar.gz", blood = "blood", blood_dev = "blood-dev", std_store = "std-store"):
    return struct(
        compatible_with = [
            "@platforms//os:" + os,
            "@platforms//cpu:" + cpu,
        ],
        # Release archive extension, and where the archive keeps each part of the SDK.
        archive_ext = archive_ext,
        blood = blood,
        blood_dev = blood_dev,
        std_store = std_store,
    )

PLATFORMS = {
    "linux-x86_64": _platform("linux", "x86_64"),
    "linux-arm64": _platform("linux", "aarch64"),
    "macos-arm64": _platform("macos", "aarch64"),
    "windows-x86_64": _platform(
        "windows",
        "x86_64",
        archive_ext = ".zip",
        blood = "bin/blood.exe",
        blood_dev = "bin/bdev.exe",
        std_store = "share/blood/std-store",
    ),
}
