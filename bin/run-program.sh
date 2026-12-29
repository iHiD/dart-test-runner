#!/usr/bin/env bash

# Synopsis:
# Run the program in a folder once, after bin/build-program.sh has built it.

# Arguments:
# $1: path to the folder that holds the program

# Environment:
# INTEROP_CALLS and INTEROP_REPLIES are the paths of two named pipes, set by the caller.
# The program inherits them, and its library uses them to talk to the caller.

# Output:
# The program's output, error output and exit code.

# Example:
# INTEROP_CALLS=/tmp/calls INTEROP_REPLIES=/tmp/replies ./bin/run-program.sh path/to/program/folder/

if [ -z "$1" ]; then
    echo "usage: ./bin/run-program.sh path/to/program/folder/" >&2
    exit 1
fi

# The program inherits this open end of the calls pipe, so a caller that reads
# the pipe until it closes also reads the program's calls.
if [ -n "${INTEROP_CALLS:-}" ]; then
    exec 9> "${INTEROP_CALLS}"
    printf '@launched\tprograms.stdout\tprograms.executed_lines\tprograms.structured_errors\tprograms.stdout_per_line\n' >&9
fi

bin_dir="$(cd "$(dirname "$0")" && pwd)"

cd "$1" || exit 1

if [ ! -f program.dill ]; then
    echo "$1 has no built program. Run bin/build-program.sh first." >&2
    exit 1
fi

# If the program stops with an exception that nothing catches, the VM prints it
# and exits with 255, and bin/runtime-error.awk sends it on the calls pipe as data
# once the program has ended, after all its calls. If the build traced the
# program, the awk script gives each place as it is in main.dart.
errors="$(mktemp)"
dart program.dill 2> "${errors}"
exit_code=$?
cat "${errors}" >&2
if [ "${exit_code}" -eq 255 ] && [ -n "${INTEROP_CALLS:-}" ]; then
    columns=""
    [ -f .trace/columns ] && columns=.trace/columns
    awk -v dir="$(pwd)" -v columns="${columns}" -f "${bin_dir}/runtime-error.awk" "${errors}" >&9
fi
rm "${errors}"
exit "${exit_code}"
