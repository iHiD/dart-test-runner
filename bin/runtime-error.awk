# Reads what the Dart VM printed for an exception that nothing caught, and
# prints @error_raised and one @error_frame_added for each frame in main.dart.
# The VM prints "Unhandled exception:", the exception's text, then the stack
# as lines such as "#1      walk (file:///.../main.dart:4:3)". The raw text names
# files from the program's folder, which run-program.sh passes as dir.
function escape(text) {
    gsub(/\\/, "\\\\", text)
    gsub(/\t/, "\\t", text)
    gsub(/\r/, "\\r", text)
    return text
}

# When the program ran from .trace (see bin/build-program.sh), columns names the
# file written by bin/trace_lines.dart. Each place in .trace/main.dart is then
# given as the place in main.dart, and each other file in .trace as the file in
# the program's folder.
BEGIN {
    if (columns != "") {
        while ((getline row < columns) > 0) {
            split(row, field, "\t")
            calls[field[1]]++
            call_column[field[1], calls[field[1]]] = field[2]
            call_length[field[1], calls[field[1]]] = field[3]
        }
    }
}

function original_column(line, column,    i, shift) {
    shift = 0
    for (i = 1; i <= calls[line]; i++) {
        if (column + 0 < call_column[line, i] + shift + call_length[line, i]) break
        shift += call_length[line, i]
    }
    return column - shift
}

function untrace(text,    out, place) {
    out = ""
    while (match(text, /\/\.trace\/main\.dart:[0-9]+:[0-9]+/)) {
        split(substr(text, RSTART + 8, RLENGTH - 8), place, ":")
        out = out substr(text, 1, RSTART - 1) "/main.dart:" place[2] ":" original_column(place[2], place[3])
        text = substr(text, RSTART + RLENGTH)
    }
    text = out text
    gsub(/\/\.trace\//, "/", text)
    return text
}

{
    if (columns != "") $0 = untrace($0)
    text = $0
    if (dir != "") gsub("file://" dir "/", "", text)
    raw = raw (NR > 1 ? "\\n" : "") escape(text)
}

/^Unhandled exception:$/ { reading = 1; next }
reading && /^#[0-9]+ / {
    reading = 0
    stack = 1
}
reading { message = message (message == "" ? "" : "\\n") escape($0); next }
stack && /^#[0-9]+ / && match($0, /\/main\.dart:[0-9]+:[0-9]+\)$/) {
    split(substr($0, RSTART + 11, RLENGTH - 12), place, ":")
    name = $0
    sub(/^#[0-9]+ +/, "", name)
    sub(/ \(.*$/, "", name)
    if (name == "main") name = ""
    frames++
    line[frames] = place[1]
    column[frames] = place[2]
    function_name[frames] = name
}
END {
    if (message == "") exit
    # The text starts with the exception's class when it has the form
    # "RangeError (index): ..." or "FormatException: ...".
    type = ""
    if (match(message, /^[A-Z][A-Za-z0-9_]*($|[ :(])/)) {
        type = substr(message, 1, RLENGTH)
        sub(/[ :(]$/, "", type)
    }
    printf "@error_raised\truntime\t%s\t%s\t%s", line[1], type, message
    if (frames) printf "\tfile\tmain.dart\tstart_column\t%s", column[1]
    printf "\traw\t%s\n", raw
    for (i = 1; i <= frames; i++) printf "@error_frame_added\t%s\tmain.dart\t%s\n", line[i], function_name[i]
}
