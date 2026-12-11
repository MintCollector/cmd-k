#!/bin/sh
# Flags UI values that should come from Theme (see docs/design.md): raw colours, and literal
# numbers for spacing, sizes, radii, strokes, fonts, ratios and opacity. Theme.swift is where they
# live, so it is skipped. A line can opt out with `// design-ok: <reason>` (the reason is required).
# Text in string literals and trailing comments is ignored.
#
#   scripts/check-design.sh [dir]     default: Sources/CmdK. Exit 1 when anything is flagged.
dir=${1:-Sources/CmdK}
find "$dir" -name '*.swift' ! -name 'Theme.swift' -print0 | xargs -0 awk '
    # A number other than 0, maybe after a ternary: "4", "large ? 4 : 2".
    BEGIN { num = "[ (]*([^,)]*[?:] *)?-?([1-9]|0\\.)" }
    /^[ \t]*\/\// || /\/\/ design-ok: *[^ ]/ { next }
    {
        code = $0
        gsub(/"([^"\\]|\\.)*"/, "\"\"", code)   # string literals
        sub(/[ \t]*\/\/.*$/, "", code)            # trailing comment
        why = ""
        if (code ~ /(^|[^A-Za-z])(Color)?\.(red|orange|yellow|green|mint|teal|cyan|blue|indigo|purple|pink|brown|gray|white|black)([^A-Za-z]|$)/) why = "raw colour: use Theme.Tint"
        else if (code ~ /NSColor\.(system|white|black|red|orange|green|gray)/) why = "raw colour: use Theme.Tint"
        else if (code ~ /accentColor/) why = "accentColor: use Theme.Tint.opens"
        else if (code ~ /Color\((red|white|hue):/) why = "literal colour: add it to Theme"
        else if (code ~ "\\.padding\\(((\\.[A-Za-z]+|\\[[^]]*\\]), *)?" num) why = "literal padding: use Theme.Space"
        else if (code ~ "(^|[^A-Za-z])spacing:" num) why = "literal spacing: use Theme.Space"
        else if (code ~ "(^|[^A-Za-z])(cornerRadius|radius)[:(]" num) why = "literal radius: use Theme.Radius"
        else if (code ~ "(^|[^A-Za-z])lineWidth:" num) why = "literal stroke: use Theme.Stroke"
        else if (code ~ "(^|[^A-Za-z])(size|ofSize):" num) why = "literal size: use Theme.Icon or Theme.Font"
        else if (code ~ "(^|[^A-Za-z])(width|height|minWidth|minHeight|maxWidth|maxHeight|idealWidth|minLength|min|ideal|max|x|y):" num) why = "literal size: use Theme.Layout, Icon or Height"
        else if (code ~ "\\.(lineSpacing|kerning|tracking|scaleEffect)\\(" num) why = "literal text or scale value: add it to Theme"
        else if (code ~ /Theme\.[A-Za-z.]+ *[-+*\/] *-?[0-9]/) why = "arithmetic on a token: add a token for the result"
        else if (code ~ /CGFloat *= *-?([1-9]|0\.)/) why = "literal size default: use a Theme token"
        else if (code ~ /[*\/] *0\.[0-9]/) why = "literal ratio: add it to Theme.Layout"
        else if (code ~ /opacity\([^)]*[0-9]*\.[0-9]/) why = "literal opacity: use Theme.Fill or Theme.Fade"
        if (why != "") { sub(/^[ \t]+/, ""); printf "%s:%d: %s: %s\n", FILENAME, FNR, why, $0; bad = 1 }
    }
    END { exit bad }
' || exit 1
