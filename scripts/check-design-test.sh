#!/bin/sh
# Self-test for check-design.sh: every code line of Bad.swift is flagged, no line of Good.swift is.
dir=$(dirname "$0")
fixtures="$dir/check-design-fixture"
out=$("$dir/check-design.sh" "$fixtures"); status=$?
want=$(grep -cvE '^[[:space:]]*(//|$)' "$fixtures/Bad.swift")
bad=$(printf '%s\n' "$out" | grep -c 'Bad.swift:')
good=$(printf '%s\n' "$out" | grep -c 'Good.swift:')
if [ "$status" -ne 1 ] || [ "$bad" -ne "$want" ] || [ "$good" -ne 0 ]; then
    printf '%s\n' "$out"
    grep -nvE '^[[:space:]]*(//|$)' "$fixtures/Bad.swift" | while IFS=: read -r n _; do
        printf '%s\n' "$out" | grep -q "Bad.swift:$n:" || echo "missed: Bad.swift:$n: $(sed -n "${n}p" "$fixtures/Bad.swift")"
    done
    echo "check-design-test: FAIL (exit $status, Bad hits $bad of $want, Good hits $good of 0)"
    exit 1
fi
echo "check-design-test: ok"
