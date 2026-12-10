-module(llvm_profile_file_tests).

-include_lib("eunit/include/eunit.hrl").

%% Under coverage on Linux %b (the build id) is added before %m, so that
%% two shared libraries with the same layout write separate profiles.
%% Otherwise the value is left as set. Bazel sets COVERAGE_OUTPUT_FILE
%% only for a coverage run.
llvm_profile_file_test() ->
    ?assertEqual(expected(os:type()), os:getenv("LLVM_PROFILE_FILE")).

expected(OsType) ->
    expected(OsType, os:getenv("COVERAGE_OUTPUT_FILE") =/= false).

expected({unix, linux}, true) -> "prof/%h-%p-%b-%m.profraw";
expected(_, _) -> "prof/%h-%p-%m.profraw".
