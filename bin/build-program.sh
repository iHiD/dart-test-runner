#!/usr/bin/env bash

# Synopsis:
# Build the program in a folder once, so bin/run-program.sh can run it any number of times.

# Arguments:
# $1: path to the folder that holds the program, with main.dart as its entry file

# Output:
# The compiler's output, error output and exit code.
# The built program is left in the folder as `program.dill`.

# Example:
# ./bin/build-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/build-program.sh path/to/program/folder/" >&2
    exit 1
fi

if [ -n "${INTEROP_CALLS:-}" ]; then
    printf '@launched\tprograms.stdout\tprograms.executed_lines\tprograms.structured_errors\tprograms.stdout_per_line\n' > "${INTEROP_CALLS}"
fi

bin_dir="$(cd "$(dirname "$0")" && pwd)"

cd "$1" || exit 1

# worlds_main.dart runs main.dart's main with each print sent with its line (see
# bin/worlds_stdout.dart), and the build compiles it in place of main.dart.
cp "${bin_dir}/worlds_stdout.dart" .
printf "import 'main.dart' as program;\nimport 'worlds_stdout.dart';\n\nvoid main() => run(program.main);\n" > worlds_main.dart

# .trace holds a copy of the program in which main.dart has calls that send each
# line it runs (see bin/trace_lines.dart). The build compiles that copy. If
# main.dart can't be traced, or the copy doesn't compile, the build compiles
# worlds_main.dart as it is, and if that doesn't compile either, main.dart, so a
# program that doesn't compile gives the compiler's own error.
# .trace/columns says where the calls went, so bin/run-program.sh can give an
# error's column in main.dart.
rm -rf .trace
mkdir .trace
cp ./*.dart "${bin_dir}/worlds_line_trace.dart" .trace/
if "${bin_dir}/../tracer/trace_lines" main.dart .trace/columns > .trace/main.dart 2> /dev/null \
    && dart --snapshot-kind=kernel --snapshot=program.dill .trace/worlds_main.dart > /dev/null 2>&1; then
    exit 0
fi
rm -rf .trace

if dart --snapshot-kind=kernel --snapshot=program.dill worlds_main.dart > /dev/null 2>&1; then
    exit 0
fi

# A kernel snapshot holds the compiled program, and making one doesn't run it.
# If main.dart doesn't compile, the caller also gets each error as data, read from the compiler's output.
output="$(dart --snapshot-kind=kernel --snapshot=program.dill main.dart 2>&1)"
exit_code=$?
[ -n "${output}" ] && printf '%s\n' "${output}"
if [ "${exit_code}" -ne 0 ] && [ -n "${INTEROP_CALLS:-}" ]; then
    printf '%s\n' "${output}" | awk -f "${bin_dir}/compile-error.awk" >> "${INTEROP_CALLS}"
fi
exit "${exit_code}"
