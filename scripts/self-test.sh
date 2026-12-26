#!/bin/sh
# End-to-end self-test for the blood-oracle binary.
# Checks parity pass, parity mismatch exit code, SHA-256 agreement with sha256sum,
# JSON validity, SVG output, the regression gate, and failing commands.
set -u
BIN=${1:-./blood-oracle}
TMP=$(mktemp -d)
trap 'rm -rf "$TMP"' EXIT
fails=0

check() {
    name=$1
    shift
    if "$@"; then
        echo "ok   $name"
    else
        echo "FAIL $name"
        fails=$((fails + 1))
    fi
}

"$BIN" self-test || fails=$((fails + 1))

"$BIN" --baseline "printf 'hello\\n'" --candidate "echo hello" --rounds 4 --json > "$TMP/same.json"
code=$?
check "identical outputs exit 0" test "$code" -eq 0
check "identical outputs parity_ok true" grep -q '"parity_ok":true' "$TMP/same.json"
want=$(printf 'hello\n' | sha256sum | cut -d' ' -f1)
check "baseline sha256 matches sha256sum ($want)" grep -q "\"baseline_sha256\":\"$want\"" "$TMP/same.json"
check "candidate sha256 matches sha256sum" grep -q "\"candidate_sha256\":\"$want\"" "$TMP/same.json"
if command -v python3 >/dev/null 2>&1; then
    check "json output parses" sh -c 'python3 -m json.tool "$1" > /dev/null' _ "$TMP/same.json"
fi
if command -v jq >/dev/null 2>&1; then
    check "json output parses with jq" sh -c 'jq -e . "$1" > /dev/null' _ "$TMP/same.json"
fi

"$BIN" --baseline "printf 'hello\\n'" --candidate "echo hellp" --rounds 3 --json > "$TMP/diff.json"
code=$?
check "differing outputs exit 1" test "$code" -eq 1
check "differing outputs parity_ok false" grep -q '"parity_ok":false' "$TMP/diff.json"
check "differing outputs verdict parity_mismatch" grep -q '"verdict":"parity_mismatch"' "$TMP/diff.json"

"$BIN" --baseline "printf 'hello\\n'" --candidate "echo hellp" --rounds 3 --no-fail-on-diff --json > "$TMP/diff2.json"
code=$?
check "--no-fail-on-diff exits 0 on mismatch" test "$code" -eq 0

"$BIN" --baseline "printf 'a\\377b'" --candidate "printf 'a\\376b'" --rounds 2 --json > "$TMP/bin.json"
code=$?
check "binary stdout mismatch detected" test "$code" -eq 1
wb=$(printf 'a\377b' | sha256sum | cut -d' ' -f1)
check "binary stdout sha256 matches sha256sum" grep -q "\"baseline_sha256\":\"$wb\"" "$TMP/bin.json"

"$BIN" --baseline "sleep 0.01; echo x" --candidate "sleep 0.08; echo x" --warmup 0 --rounds 3 --max-regression-pct 20 --json > "$TMP/reg.json"
code=$?
check "regression beyond --max-regression-pct exits 3" test "$code" -eq 3

"$BIN" --baseline "echo x" --candidate "exit 5" --rounds 2 --json > "$TMP/fail.json"
code=$?
check "failing command exits 4" test "$code" -eq 4

"$BIN" --baseline "echo x" --candidate "echo x" --rounds 2 --svg "$TMP/card.svg" > /dev/null
check "svg written" test -s "$TMP/card.svg"
check "svg has root element" grep -q '<svg xmlns="http://www.w3.org/2000/svg"' "$TMP/card.svg"
check "svg closes" grep -q '</svg>' "$TMP/card.svg"
check "svg carries bloodrust.dev footer" grep -q 'bloodrust.dev' "$TMP/card.svg"
if command -v python3 >/dev/null 2>&1; then
    check "svg is well-formed XML" python3 -c "import sys, xml.dom.minidom; xml.dom.minidom.parse(sys.argv[1])" "$TMP/card.svg"
fi

"$BIN" --baseline "echo x" > /dev/null 2>&1
code=$?
check "missing --candidate exits 2" test "$code" -eq 2

if [ "$fails" -eq 0 ]; then
    echo "self-test script: all checks passed"
    exit 0
fi
echo "self-test script: $fails checks failed"
exit 1
