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
    printf '@launched\tprograms.stdout\tprograms.structured_errors\n' > "${INTEROP_CALLS}"
fi

bin_dir="$(cd "$(dirname "$0")" && pwd)"

cd "$1" || exit 1

# A kernel snapshot holds the compiled program, and making one doesn't run it.
# If main.dart doesn't compile, the caller also gets each error as data, read from the compiler's output.
output="$(dart --snapshot-kind=kernel --snapshot=program.dill main.dart 2>&1)"
exit_code=$?
[ -n "${output}" ] && printf '%s\n' "${output}"
if [ "${exit_code}" -ne 0 ] && [ -n "${INTEROP_CALLS:-}" ]; then
    printf '%s\n' "${output}" | awk -f "${bin_dir}/compile-error.awk" >> "${INTEROP_CALLS}"
fi
exit "${exit_code}"
