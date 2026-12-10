load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

def _script(env):
    # Coverage builds add other FileWrite actions, so pick the one that
    # writes the test executable.
    executable = analysistest.target_under_test(env)[DefaultInfo].files_to_run.executable
    writes = [
        a
        for a in analysistest.target_actions(env)
        if a.mnemonic == "FileWrite" and executable in a.outputs.to_list()
    ]
    asserts.equals(env, 1, len(writes), "expected one FileWrite action for the test script")
    return writes[0].content if writes else ""

def _has_coverdata_to_lcov(env):
    target = analysistest.target_under_test(env)
    return "coverdata_to_lcov" in [
        f.basename
        for f in target[DefaultInfo].default_runfiles.files.to_list()
    ]

def _check(env, expected, unexpected):
    script = _script(env)
    for s in expected:
        asserts.true(env, s in script, "missing {}:\n{}".format(repr(s), script))
    for s in unexpected:
        asserts.false(env, s in script, "unexpected {}:\n{}".format(repr(s), script))

# The scripts start cover only when coverage is enabled in the build and
# Bazel's collect_coverage.sh sets COVERAGE. Without coverage they ignore a
# COVERAGE from the environment, since coverdata_to_lcov is not in the
# runfiles then.

_POSIX_ON = 'if [ -n "1" ] && [ -n "${COVERAGE}" ]; then'
_POSIX_OFF = 'if [ -n "" ] && [ -n "${COVERAGE}" ]; then'
_WINDOWS_ON = 'if [1] == [] set "COVERAGE="'
_WINDOWS_OFF = 'if [] == [] set "COVERAGE="'

def _posix_coverage_impl(ctx):
    env = analysistest.begin(ctx)
    _check(env, [_POSIX_ON, "coverdata_to_lcov"], [_POSIX_OFF])
    asserts.true(env, _has_coverdata_to_lcov(env), "coverdata_to_lcov not in runfiles")
    return analysistest.end(env)

def _posix_no_coverage_impl(ctx):
    env = analysistest.begin(ctx)
    _check(env, [_POSIX_OFF], [_POSIX_ON])
    asserts.false(env, _has_coverdata_to_lcov(env), "coverdata_to_lcov in runfiles")
    return analysistest.end(env)

def _ct_windows_coverage_impl(ctx):
    env = analysistest.begin(ctx)
    _check(
        env,
        [
            _WINDOWS_ON,
            "ct.cover.spec",
            '{incl_app, \'coverage_script_test\', details}.> "%COVER_SPEC%"',
            '{export, "%COVERAGE_OUT%"}.>> "%COVER_SPEC%"',
            ": ^\r\n    -hidden ^\r\n    -sname ct-coverage_script_test-ct_windows %COVER_ARGS% ",
            "if not [%CT_RUN_ERRORLEVEL%] == [0] exit /b %CT_RUN_ERRORLEVEL%",
            "coverdata_to_lcov",
        ],
        [_WINDOWS_OFF],
    )
    asserts.true(env, _has_coverdata_to_lcov(env), "coverdata_to_lcov not in runfiles")
    return analysistest.end(env)

def _eunit_windows_coverage_impl(ctx):
    env = analysistest.begin(ctx)
    _check(
        env,
        [
            _WINDOWS_ON,
            "if defined COVERAGE set COVER_ARGS=-cover_dirs  -cover_out \"%COVERAGE_OUT%\"",
            "-pa ../../private/coverage_script_test %COVER_ARGS% ",
            '-eval "%COVER_PRE%case eunit:test(',
            "%COVER_POST%halt()",
            "coverdata_to_lcov",
        ],
        [_WINDOWS_OFF],
    )
    asserts.true(env, _has_coverdata_to_lcov(env), "coverdata_to_lcov not in runfiles")
    return analysistest.end(env)

def _windows_no_coverage_impl(ctx):
    env = analysistest.begin(ctx)
    _check(env, [_WINDOWS_OFF], [_WINDOWS_ON])
    asserts.false(env, _has_coverdata_to_lcov(env), "coverdata_to_lcov in runfiles")
    return analysistest.end(env)

_ON = {"//command_line_option:collect_code_coverage": True}
_OFF = {"//command_line_option:collect_code_coverage": False}

posix_coverage_test = analysistest.make(_posix_coverage_impl, config_settings = _ON)
posix_no_coverage_test = analysistest.make(_posix_no_coverage_impl, config_settings = _OFF)
ct_windows_coverage_test = analysistest.make(_ct_windows_coverage_impl, config_settings = _ON)
eunit_windows_coverage_test = analysistest.make(_eunit_windows_coverage_impl, config_settings = _ON)
windows_no_coverage_test = analysistest.make(_windows_no_coverage_impl, config_settings = _OFF)

def coverage_script_test_suite(name):
    tests = {
        "ct_posix_coverage_test": (posix_coverage_test, ":ct_posix"),
        "ct_posix_no_coverage_test": (posix_no_coverage_test, ":ct_posix"),
        "ct_windows_coverage_test": (ct_windows_coverage_test, ":ct_windows"),
        "ct_windows_no_coverage_test": (windows_no_coverage_test, ":ct_windows"),
        "eunit_posix_coverage_test": (posix_coverage_test, ":eunit_posix"),
        "eunit_posix_no_coverage_test": (posix_no_coverage_test, ":eunit_posix"),
        "eunit_windows_coverage_test": (eunit_windows_coverage_test, ":eunit_windows"),
        "eunit_windows_no_coverage_test": (windows_no_coverage_test, ":eunit_windows"),
    }
    for test_name, (rule, target) in tests.items():
        rule(name = test_name, target_under_test = target)
    native.test_suite(
        name = name,
        tests = [":" + t for t in tests],
    )
