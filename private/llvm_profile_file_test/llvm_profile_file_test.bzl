load("@bazel_skylib//lib:unittest.bzl", "analysistest", "asserts")

_REWRITE = "LLVM_PROFILE_FILE//\\%m/%b-%m"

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

def _rewrite_test_impl(ctx):
    env = analysistest.begin(ctx)
    script = _script(env)
    asserts.true(env, _REWRITE in script, "LLVM_PROFILE_FILE rewrite missing:\n" + script)
    return analysistest.end(env)

rewrite_test = analysistest.make(
    _rewrite_test_impl,
    config_settings = {"//command_line_option:collect_code_coverage": True},
)

def _no_rewrite_test_impl(ctx):
    env = analysistest.begin(ctx)
    script = _script(env)
    asserts.false(env, "LLVM_PROFILE_FILE" in script, "LLVM_PROFILE_FILE touched without coverage:\n" + script)
    return analysistest.end(env)

no_rewrite_test = analysistest.make(
    _no_rewrite_test_impl,
    config_settings = {"//command_line_option:collect_code_coverage": False},
)

def llvm_profile_file_test_suite(name):
    tests = []
    for target in ["ct", "eunit"]:
        rewrite_test(
            name = target + "_coverage_test",
            target_under_test = ":" + target,
        )
        no_rewrite_test(
            name = target + "_no_coverage_test",
            target_under_test = ":" + target,
        )
        tests.extend([
            ":" + target + "_coverage_test",
            ":" + target + "_no_coverage_test",
        ])
    native.test_suite(
        name = name,
        tests = tests,
    )
