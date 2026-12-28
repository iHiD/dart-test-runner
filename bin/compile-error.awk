# Reads what the Dart compiler printed when main.dart didn't compile, and
# prints an @error_raised event for each error, such as
# "main.dart:2:15: Error: A value of type 'String' can't be assigned ...".
# The lines after each error, which show the code, go in its raw text.
function escape(text) {
    gsub(/\\/, "\\\\", text)
    gsub(/\t/, "\\t", text)
    gsub(/\r/, "\\r", text)
    return text
}

function flush() {
    if (count) printf "@error_raised\tcompile\t%s\t\t%s\tfile\tmain.dart\tstart_column\t%s\traw\t%s\n", error_line, message, error_column, raw
}

match($0, /^main\.dart:[0-9]+:[0-9]+: Error: /) {
    flush()
    count++
    split(substr($0, 11), place, ":")
    error_line = place[1]
    error_column = place[2]
    message = escape(substr($0, RLENGTH + 1))
    raw = escape($0)
    next
}
count && !/^main\.dart:[0-9]+:[0-9]+: / { raw = raw "\\n" escape($0) }

END { flush() }
