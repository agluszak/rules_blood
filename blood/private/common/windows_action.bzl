"""Shell-free actions for Windows execution platforms, run by `cmd.exe` from a generated script.

These cover only what must run before the Blood-written action tool exists: building that tool,
and checking the SDK's version. Every other action uses the tool itself.
"""

load(":escape_label.bzl", "is_absolute_path")

_PROLOGUE = [
    "@echo off",
    "setlocal EnableExtensions DisableDelayedExpansion",
]

# Windows cannot delete a file that a virus scanner or an exiting process still holds, so retry
# for a few seconds.
_REMOVE_WORK_DIR = [
    'cd /d "%EXECROOT%"',
    'rmdir /s /q "%WORK%" 2>nul',
    'for /l %%i in (1,1,5) do if exist "%WORK%" (ping -n 2 127.0.0.1 >nul & rmdir /s /q "%WORK%" 2>nul)',
]

# Scripts that start within the same second draw the same %RANDOM% sequence, so the name also
# identifies the action. `mkdir` fails if another build already took the directory.
def _make_work_dir(action_id):
    return [
        'set "EXECROOT=%CD%"',
        "set TRIES=0",
        ":make_work_dir",
        "set /a TRIES+=1",
        "if %TRIES% gtr 100 (echo rules_blood: cannot create a work directory 1>&2 & exit /b 1)",
        'set "WORK=%TEMP%\\rules_blood_{}_%RANDOM%"'.format(action_id),
        'mkdir "%WORK%" 2>nul || goto make_work_dir',
    ]

def batch_quote(arg):
    """Quote one argument for a program started from a batch file.

    Args:
        arg: str, the argument.

    Returns:
        The quoted argument.
    """
    for bad in ('"', "\n", "\r"):
        if bad in arg:
            fail("Cannot pass {} to a Windows action.".format(repr(arg)))

    # A backslash before the closing quote would escape it.
    trailing = len(arg) - len(arg.rstrip("\\"))
    return '"' + arg.replace("%", "%%") + "\\" * trailing + '"'

def _native(path):
    return path.replace("/", "\\")

def _abs(path):
    native = _native(path).replace("%", "%%")
    return native if is_absolute_path(path) else "%EXECROOT%\\" + native

def _set(name, value):
    return 'set "{}={}"'.format(name, value)

def compile_script(
        *,
        blood,
        std_store,
        copies,
        blood_args,
        out = None,
        marker = None,
        cc = "",
        ld = "",
        wasm_ld = "",
        cpu = ""):
    """Render a batch script that stages a Blood workspace and runs `blood` in it.

    Args:
        blood: Path of the compiler.
        std_store: Path of the `std-store` directory.
        copies: List of `(source path, workspace-relative destination)` pairs.
        blood_args: Arguments for `blood`.
        out: Optional output path, passed as `-o`.
        marker: Optional path of a marker file written on success.
        cc: Optional `BLOOD_CC` path.
        ld: Optional `BLOOD_LD` path.
        wasm_ld: Optional `BLOOD_WASM_LD` path.
        cpu: Optional `BLOOD_CPU` value.

    Returns:
        Lines of the script.
    """
    lines = _PROLOGUE + _make_work_dir("%x" % (hash(out or marker or "") & 0xffffffff)) + [
        'mkdir "%WORK%\\{}"'.format(name)
        for name in ("ws", "db", "home", "cache", "state", "tmp")
    ]

    dirs = {_native(dst).rpartition("\\")[0]: None for _, dst in copies}
    lines.extend(['mkdir "%WORK%\\ws\\{}" 2>nul'.format(d.replace("%", "%%")) for d in dirs if d])
    for src, dst in copies:
        lines.append('copy /Y "{}" "%WORK%\\ws\\{}" >nul || goto failed'.format(
            _abs(src),
            _native(dst).replace("%", "%%"),
        ))

    lines.extend([
        _set("HOME", "%WORK%\\home"),
        _set("XDG_CACHE_HOME", "%WORK%\\cache"),
        _set("XDG_STATE_HOME", "%WORK%\\state"),
        _set("LOCALAPPDATA", "%WORK%\\cache"),
        _set("TMPDIR", "%WORK%\\tmp"),
        _set("TEMP", "%WORK%\\tmp"),
        _set("TMP", "%WORK%\\tmp"),
        _set("BLOOD_TOOLCHAIN", "local"),
        _set("BLOOD_TOOLCHAIN_AUTO", "0"),
        _set("BLOOD_OFFLINE", "1"),
        _set("BLOOD_CALLS", "off"),
        _set("BLOOD_STD_STORE", _abs(std_store)),
    ])
    for name, path in (("BLOOD_CC", cc), ("BLOOD_LD", ld), ("BLOOD_WASM_LD", wasm_ld)):
        if path:
            lines.append(_set(name, _abs(path)))
            lines.append(_set("PATH", _abs(path).rpartition("\\")[0] + ";%PATH%"))
    if cpu:
        lines.append(_set("BLOOD_CPU", cpu))

    command = ['"{}"'.format(_abs(blood)), "--db", '"%WORK%\\db"'] + [batch_quote(a) for a in blood_args]
    if out != None:
        command += ["-o", '"{}"'.format(_abs(out))]
    lines.extend([
        'cd /d "%WORK%\\ws" || goto failed',
        " ".join(command) + ' >"%WORK%\\blood.log" 2>&1',
        # Not `if errorlevel 1`, which misses the negative codes of crashed programs.
        'if not "%ERRORLEVEL%"=="0" goto failed',
    ])
    if marker != None:
        lines.append('echo ok>"{}"'.format(_abs(marker)))
    lines.extend(_REMOVE_WORK_DIR + [
        "exit /b 0",
        ":failed",
        'if exist "%WORK%\\blood.log" type "%WORK%\\blood.log" 1>&2',
    ] + _REMOVE_WORK_DIR + [
        "exit /b 1",
    ])
    return lines

def version_script(*, blood, version, out):
    """Render a batch script that checks `blood --version` and records its first line.

    Args:
        blood: Path of the compiler.
        version: Expected version.
        out: Output path.

    Returns:
        Lines of the script.
    """
    expected = "blood " + version
    out = _native(out).replace("%", "%%")
    return _PROLOGUE + [
        _set("BLOOD_TOOLCHAIN", "local"),
        _set("BLOOD_TOOLCHAIN_AUTO", "0"),
        _set("BLOOD_OFFLINE", "1"),
        _set("BLOOD_CALLS", "off"),
        _set("LINE", ""),
        '"{}" --version >"{}"'.format(_native(blood).replace("%", "%%"), out),
        'set /p LINE=<"{}"'.format(out),
        'if "%LINE%"=="{}" exit /b 0'.format(expected),
        'if "%LINE:~0,{}%"=="{} " exit /b 0'.format(len(expected) + 1, expected),
        "echo Blood toolchain version mismatch. Expected '{} ...' but got '%LINE%'. 1>&2".format(expected),
        "exit /b 1",
    ]

def run_batch(ctx, *, script, lines, inputs = depset(), tools = [], **kwargs):
    """Register an action that runs a generated batch script.

    Args:
        ctx: Rule context.
        script: `File` to write the script to.
        lines: Lines of the script.
        inputs: depset of input `File`s.
        tools: List or depset of tools.
        **kwargs: Passed to `ctx.actions.run`.
    """

    # cmd.exe finds labels reliably only in files with CRLF line endings.
    ctx.actions.write(script, "\r\n".join(lines + [""]), is_executable = True)
    ctx.actions.run(
        executable = "cmd.exe",
        arguments = ["/d", "/c", _native(script.path)],
        inputs = depset([script], transitive = [inputs]),
        tools = tools,
        # Lets `--action_env` pass variables such as LIB when Clang cannot find the Windows SDK.
        use_default_shell_env = True,
        **kwargs
    )
