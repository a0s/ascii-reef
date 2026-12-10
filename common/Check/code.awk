# What the lint reads of a Swift file: every line as it is, its comments blanked out, so that a word in a comment
# breaks no rule. Strings are kept: a `//` in one starts no comment.
{
    out = ""
    n = length($0)
    i = 1
    while (i <= n) {
        c = substr($0, i, 1)
        two = substr($0, i, 2)
        three = substr($0, i, 3)
        if (depth > 0) {
            if (two == "/*") { depth++; out = out "  "; i += 2 }
            else if (two == "*/") { depth--; out = out "  "; i += 2 }
            else { out = out " "; i++ }
        } else if (long) {
            if (three == "\"\"\"") { long = 0; out = out three; i += 3 }
            else if (c == "\\") { out = out two; i += 2 }
            else { out = out c; i++ }
        } else if (quoted) {
            if (c == "\\") { out = out two; i += 2 }
            else { if (c == "\"") quoted = 0; out = out c; i++ }
        } else if (two == "//") {
            break
        } else if (two == "/*") {
            depth = 1; out = out "  "; i += 2
        } else if (three == "\"\"\"") {
            long = 1; out = out three; i += 3
        } else {
            if (c == "\"") quoted = 1
            out = out c; i++
        }
    }
    quoted = 0
    print out
}
