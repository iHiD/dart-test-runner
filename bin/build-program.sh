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
    printf '@launched\tprograms.stdout\tprograms.stdout_per_line\n' > "${INTEROP_CALLS}"
fi

bin_dir="$(cd "$(dirname "$0")" && pwd)"

cd "$1" || exit 1

# worlds_main.dart runs main.dart's main with each print sent with its line (see
# bin/worlds_stdout.dart), and the build compiles it. If it doesn't compile, the
# build compiles main.dart as it is, so a program that doesn't compile gives the
# compiler's own error.
cp "${bin_dir}/worlds_stdout.dart" .
printf "import 'main.dart' as program;\nimport 'worlds_stdout.dart';\n\nvoid main() => run(program.main);\n" > worlds_main.dart
if dart --snapshot-kind=kernel --snapshot=program.dill worlds_main.dart > /dev/null 2>&1; then
    exit 0
fi

# A kernel snapshot holds the compiled program, and making one doesn't run it.
exec dart --snapshot-kind=kernel --snapshot=program.dill main.dart
