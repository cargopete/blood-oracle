# blood-oracle

Standalone differential benchmark and bit-for-bit parity runner written 100% in Blood.
Core engine of [bloodrust.dev](https://bloodrust.dev).

`blood-oracle` runs a baseline command and a candidate command head to head, interleaved,
times each run with a monotonic nanosecond clock, and checks that both commands write the
same stdout bytes. It reports min, median, p95, max, and the speedup, prints a compact JSON
object for coding agents, and can write a dark-mode SVG receipt card.

## Build

Requires the Blood compiler. Developed and tested with `blood 0.0.22`.

```sh
make release        # blood build --release -o blood-oracle
make test           # blood test
make self-test      # built-in checks plus scripts/self-test.sh
make install        # installs to ~/.local/bin
```

## Usage

```sh
blood-oracle --baseline "python3 examples/sum_squares.py 2000000" \
  --candidate "perl examples/sum_squares.pl 2000000" \
  --warmup 2 --rounds 10 --name "sum of squares 1..2000000: python3 vs perl" \
  --svg examples/receipt.svg
```

| Flag | Meaning |
|---|---|
| `--baseline <cmd>` | Shell command for the baseline, run with `/bin/sh -c` |
| `--candidate <cmd>` | Shell command for the candidate, run with `/bin/sh -c` |
| `--warmup <n>` | Untimed warmup runs per side (default 1). Their stdout still counts for parity and stability |
| `--rounds <n>` | Measured rounds (default 10). Even rounds run baseline first, odd rounds run candidate first |
| `--name <title>` | Title for the text report and the SVG card |
| `--json` | Print one compact JSON object |
| `--svg <path>` | Write a dark-mode SVG benchmark receipt card |
| `--fail-on-diff` | Exit 1 on a parity mismatch (default) |
| `--no-fail-on-diff` | Report a parity mismatch but exit 0 |
| `--max-regression-pct <p>` | Exit 3 if the candidate median is slower than the baseline median by more than p percent |
| `self-test` | Run the built-in checks |
| `--help`, `--version` | Help and version |

Exit codes: 0 ok, 1 parity mismatch or unstable output, 2 usage or runtime error, 3 regression, 4 a command exited nonzero.

## How it measures

- Each command runs as `/bin/sh -c <cmd>` with stdout redirected to a temp file. The file is read back as raw bytes, so invalid UTF-8 is compared byte for byte. Blood's captured `str` output replaces invalid UTF-8, which is why stdout goes through a file.
- Wall time is the monotonic clock (`std.sys.Clock.now`) from just before spawn to just after reap, in nanoseconds, reported in milliseconds.
- Rounds alternate order so neither side always runs first or second.
- Parity compares the exact stdout bytes of the baseline and the candidate. If either side's stdout changes between its own runs, the output is marked unstable and `parity_ok` is false.
- SHA-256 is implemented in Blood in `src/sha256.blood` and checked against `sha256sum`.
- Speedup is baseline median divided by candidate median. A value above 1 means the candidate is faster.

Blood 0.0.22 expresses effects as services and layers. `blood-oracle` uses three services:
`Runner` (process execution and stdout capture), `BenchClock` (monotonic time), and `Emit`
(report output). The live layers are wired in `main`, so the comparison logic does not call
the host directly.

## Verified output

All output below comes from real runs of the release binary built with blood 0.0.22 on Linux x86_64.
The text report and the JSON report are separate runs, so their timings differ.

Head-to-head text report, exit code 0:

```text
blood-oracle: sum of squares 1..2000000: python3 vs perl
  baseline:  python3 examples/sum_squares.py 2000000
  candidate: perl examples/sum_squares.pl 2000000
  rounds: 10 measured, 2 warmup, interleaved
  baseline   min 156.013 ms  median 169.552 ms  p95 190.709 ms  max 190.709 ms
  candidate  min 57.997 ms  median 62.684 ms  p95 72.586 ms  max 72.586 ms
  speedup: 2.705x (baseline median / candidate median)
  baseline  sha256 c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f (20 bytes)
  candidate sha256 c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f (20 bytes)
  parity: ok, stdout is bit-for-bit identical
  verdict: pass
```

`sha256sum` of each command's stdout:

```text
c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f  -
c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f  -
```

Agent JSON (`--json`), exit code 0:

```json
{"tool":"blood-oracle","version":"0.1.0","name":"sum of squares 1..2000000: python3 vs perl","parity_ok":true,"baseline_sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","candidate_sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","baseline_ms":167.927,"candidate_ms":64.941,"speedup":2.586,"regression_pct":-61.33,"rounds":10,"warmup":2,"verdict":"pass","exit_code":0,"baseline":{"cmd":"python3 examples/sum_squares.py 2000000","min_ms":156.074,"median_ms":167.927,"p95_ms":350.116,"max_ms":350.116,"sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","stdout_bytes":20,"exit_code":0,"stable":true},"candidate":{"cmd":"perl examples/sum_squares.pl 2000000","min_ms":61.461,"median_ms":64.941,"p95_ms":125.676,"max_ms":125.676,"sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","stdout_bytes":20,"exit_code":0,"stable":true}}
```

`baseline_ms` and `candidate_ms` are the median wall times. Each side also carries min, median, p95, and max.

Parity mismatch, exit code 1:

```text
blood-oracle: blood-oracle
  baseline:  python3 examples/sum_squares.py 2000000
  candidate: python3 examples/sum_squares.py 2000001
  rounds: 3 measured, 1 warmup, interleaved
  baseline   min 163.093 ms  median 178.436 ms  p95 226.071 ms  max 226.071 ms
  candidate  min 165.359 ms  median 312.325 ms  p95 328.371 ms  max 328.371 ms
  speedup: 0.571x (baseline median / candidate median)
  baseline  sha256 c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f (20 bytes)
  candidate sha256 ce50cfa3cff8cea2acf8a9d9191aa2d1b83e6b24a47edcafd3bc67c1ef2f4046 (20 bytes)
  parity: MISMATCH
  first difference at byte 5: baseline 0x36, candidate 0x37 (lengths 20 vs 20)
  verdict: parity_mismatch
```

Regression gate with the sides swapped and `--max-regression-pct 10`, exit code 3:

```json
{"tool":"blood-oracle","version":"0.1.0","name":"blood-oracle","parity_ok":true,"baseline_sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","candidate_sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","baseline_ms":64.512,"candidate_ms":176.616,"speedup":0.365,"regression_pct":173.77,"rounds":5,"warmup":1,"verdict":"regression","exit_code":3,"baseline":{"cmd":"perl examples/sum_squares.pl 2000000","min_ms":60.931,"median_ms":64.512,"p95_ms":127.440,"max_ms":127.440,"sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","stdout_bytes":20,"exit_code":0,"stable":true},"candidate":{"cmd":"python3 examples/sum_squares.py 2000000","min_ms":170.701,"median_ms":176.616,"p95_ms":369.801,"max_ms":369.801,"sha256":"c0fa101d3c0ce35399c83b35bfab095dd6bb1b9a8aa30f157d4fbedf31f0941f","stdout_bytes":20,"exit_code":0,"stable":true}}
```

Built-in self-test:

```text
ok   sha256 empty vector
ok   sha256 abc vector
ok   sha256 multi-block vector
ok   identical outputs: parity_ok true, exit 0, sha256 matches sha256sum vector
ok   differing outputs: parity_ok false, exit 1
ok   --no-fail-on-diff: parity_ok false, exit 0
ok   binary stdout compared byte for byte
ok   nonzero candidate exit: verdict command_failed, exit 4
self-test: 8 checks passed
```

SVG receipt from the text run above: [examples/receipt.svg](examples/receipt.svg).

![blood-oracle receipt card](examples/receipt.svg)

## Layout

| File | Role |
|---|---|
| `src/main.blood` | CLI entry, exit codes, built-in self-test |
| `src/cli.blood` | Argument parsing |
| `src/effects.blood` | `Runner`, `BenchClock`, and `Emit` services |
| `src/run.blood` | Live layers: shell execution with byte-exact stdout capture |
| `src/engine.blood` | Interleaved runs, parity, stability, verdict |
| `src/stats.blood` | min, median, p95, max, speedup |
| `src/sha256.blood` | Pure-Blood SHA-256 |
| `src/report.blood` | Text, JSON, and SVG output |

## License

MIT
