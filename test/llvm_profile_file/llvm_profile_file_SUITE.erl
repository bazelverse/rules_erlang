-module(llvm_profile_file_SUITE).

-export([all/0, build_id_added/1]).

all() ->
    [build_id_added].

%% Under coverage on Linux %b (the build id) is added before %m, so that
%% two shared libraries with the same layout write separate profiles.
%% Otherwise the value is left as set. Bazel sets COVERAGE_OUTPUT_FILE
%% only for a coverage run.
build_id_added(_Config) ->
    Expected = expected(os:type()),
    Expected = os:getenv("LLVM_PROFILE_FILE").

expected(OsType) ->
    expected(OsType, os:getenv("COVERAGE_OUTPUT_FILE") =/= false).

expected({unix, linux}, true) -> "prof/%h-%p-%b-%m.profraw";
expected(_, _) -> "prof/%h-%p-%m.profraw".
