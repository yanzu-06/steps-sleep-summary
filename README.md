# Steps & Sleep Summary — 步数睡眠汇总

A MoonBit command-line tool that reads a daily steps/sleep CSV and reports
what actually happened: not just averages, but spread, trend, the link
between walking and sleeping, a weekly breakdown, and every row it had to
throw away.

MoonBit 命令行工具：读取每日步数 / 睡眠 CSV，输出汇总、离散程度、趋势、步数与睡眠的相关性、按周拆分，以及每一个被丢弃的行及其原因。

```text
TREND

  ▂▄▅▃▁▄▅▃▅▂▃▄▁▄▆▅▄▄▅▄▃▃█▄▂▄▅▆  rising, +71 steps/day
  fit r² = 0.12 · weak fit, the direction is not reliable
  first week 10,065 · last week 11,562

STEPS vs SLEEP

  r = +0.15 · negligible
  no clear linear relation between steps and sleep. Based on 28 days;
  treat as a hint, not a conclusion.
```

## Why it exists / 为什么做这个

Health apps export numbers but rarely explain them. A monthly average of
10,718 steps hides whether you walked a steady 10,000 every day or sat on
the sofa for a week and hiked twice. This tool answers the questions the
export does not:

- Is my typical day close to my average, or is the average hiding two
  extremes? → **median** and **standard deviation** alongside the mean.
- Am I genuinely improving, or did one big day fool the numbers? →
  **least-squares regression** with **r²**, which says how much to trust
  the direction.
- Do the days I walk more also come with more sleep? → **Pearson
  correlation**, always with the sample size and the caveat.
- How many days in a row did I hit the goal, and did a gap in the data
  quietly inflate that? → **gap-aware streaks**.
- What did the tool throw away, and why? → a **rejection report** per row.

## Install / 安装

Requires the [MoonBit toolchain](https://www.moonbitlang.com/download) and
`git`.

```sh
# Linux / macOS
curl -fsSL https://cli.moonbitlang.com/install/unix.sh | bash
# Windows (PowerShell)
Set-ExecutionPolicy RemoteSigned -Scope CurrentUser; irm https://cli.moonbitlang.com/install/powershell.ps1 | iex

moon update          # refresh the package registry
moon test            # 132 tests
```

## Usage / 使用

```sh
moon run main -- example/daily.csv
moon run main -- example/month.csv --chart
moon run main -- example/month.csv --goal 8000
moon run main -- example/month.csv --format json
moon run main -- example/month.csv --format markdown
moon run main -- example/messy.csv          # see the rejection report
moon run main -- --help
```

| Option | Meaning |
|---|---|
| `--goal <n>` | daily step goal, default `10000` |
| `--format <fmt>` | `text` (default), `json` or `markdown` |
| `--chart` | per-day bar chart in text output |
| `--records` | print the parsed daily records as JSON and exit |
| `-h`, `--help` | show help |

Exit codes: `0` success, `1` unreadable file, `2` bad arguments, `3` no
usable rows.

## Input / 输入格式

A CSV with a date, a step count and sleep hours:

```csv
date,steps,sleep_hours
2026-11-26,2524,7.5
2026-11-27,4281,6.8
```

`sleep_hours` is a decimal number of hours: `7.5` means 7 h 30 min.

The reader is deliberately forgiving, because real exports are messy:

- **Delimiter is detected** among `,` `;` tab and `|`.
- **The header is optional** and may be in any column order. English and
  Chinese names are recognised (`date`/`day`/`日期`,
  `steps`/`step_count`/`步数`, `sleep`/`sleep_hours`/`睡眠时长`).
- **Quotes work properly**: quoted fields may contain delimiters and
  newlines, and `""` is an escaped quote.
- **CRLF, LF and lone CR** are all accepted; a UTF-8 BOM is stripped.
- **`#` comments and blank lines** are ignored, not counted as errors.
- **Bad rows are skipped, never fatal**: each one is reported with its row
  number and a specific reason.

Run it against `example/messy.csv` to see this in action.

## Example output / 输出示例

```text
Steps & Sleep Summary
=====================

Source   example/daily.csv
Period   2026-11-26 to 2026-12-02 · 7 days
Goal     10,000 steps per day

STEPS

  Total               63,862
  Average              9,123
  Median               8,698
  Std deviation        5,502
  Best day              2026-11-29  18,145
  Quietest day           2026-11-26  2,524
  Goal met        3 of 7 days (42.9%)
  Streaks         longest 2, current 1

SLEEP

  Total               50.2 h
  Average             7.17 h
  Median              7.20 h
  Variability         0.44 h
```

Add `--chart` for the per-day view:

```text
· 2026-11-26 ████░░░░░░░░░░░░░░░░░░░░░░░░░░   2,524
· 2026-11-27 ███████░░░░░░░░░░░░░░░░░░░░░░░   4,281
✓ 2026-11-29 ██████████████████████████████  18,145
✓ 2026-11-30 ██████████████████░░░░░░░░░░░░  10,969
```

`--format markdown` produces the same figures as tables ready to paste
into an issue or a note; `--format json` keeps numbers as numbers for
scripts.

## How the numbers are computed / 计算方法

**Trend.** Ordinary least squares of daily steps against calendar day
number, not against row index — a gap in the data is a real gap in time.
The direction is only called `rising` or `falling` when the fitted change
across the whole period is at least 5% of a typical day; otherwise it is
`steady`. `r²` is always reported, so a steep slope over scattered data is
labelled unreliable instead of presented as fact.

**Correlation.** Pearson's r between the daily step count and that day's
sleep. The report always states the sample size, and never implies
causation.

**Streaks.** Counted on consecutive calendar days. A missing day breaks a
streak rather than quietly extending it.

**Data quality.** Missing dates, duplicated days, out-of-order files and
implausible values (over 60,000 steps, under 3 h sleep) are reported
rather than silently absorbed.

## Project layout / 目录结构

```text
.
├── example/
│   ├── daily.csv        # the author's own recorded week
│   ├── month.csv        # synthetic 28-day sample, clearly labelled
│   └── messy.csv        # an awkward export, for the rejection report
├── lib/
│   ├── csv/             # RFC 4180 reader: state machine, delimiter detection
│   ├── stats/           # mean, stdev, median, percentile, OLS, Pearson, moving average
│   ├── health/          # domain model, calendar arithmetic, ingest, summary,
│   │                    #   trend, correlation, weekly buckets, quality checks
│   └── report/          # formatting, block charts, text / JSON / Markdown renderers
└── main/                # CLI: argument parsing, exit codes, renderer choice
```

All parsing, statistics and formatting live in `lib`, where they are
tested directly; `main` only parses arguments and picks a renderer.

## Tests / 测试

```sh
moon test
```

132 tests: the CSV state machine including a parse/unparse round trip,
statistics checked against hand-computed values, calendar arithmetic
against known dates, regression behaviour on outliers, gap-aware streaks,
weekly reconciliation against the overall summary, JSON brace balance and
string escaping, and a guard that no renderer leaves an uninterpolated
placeholder behind.

## Data provenance / 数据来源

- `example/daily.csv` — the author's own step counts from Health Connect
  for 2026-11-26 to 2026-12-02; sleep hours are example values.
- `example/month.csv` — **synthetic** sample data, generated for
  demonstration, with two deliberate gaps. Not real measurements.
- `example/messy.csv` — hand-written to exercise the reader.

Everything is computed locally. The tool never uploads anything.

## Originality / 原创说明

Original implementation. No third-party source was ported or translated.
The CSV reader, the statistics primitives, the calendar arithmetic and the
charts are all written from scratch; the only dependencies are the MoonBit
standard library and `moonbitlang/x` for file reading.

| Dependency | License | Used for |
|---|---|---|
| `moonbitlang/core` | Apache-2.0 | standard library |
| `moonbitlang/x@0.5.10` | Apache-2.0 | reading the CSV file |

## License / 许可

MIT — see [LICENSE](LICENSE).
