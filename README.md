# Steps & Sleep Summary — 步数睡眠汇总

A MoonBit CLI tool that reads a daily steps/sleep CSV and outputs daily
summaries and trends. Built for the MoonBit 2026 December Hackathon.

MoonBit 命令行工具：读取每日步数 / 睡眠 CSV，输出汇总与趋势。为 MoonBit 2026 年
12 月黑客松参赛而做。

## What it does / 功能

- Reads a CSV with columns `date,steps,sleep_hours` （读取 `date,steps,sleep_hours`
  三列的 CSV）
- Total and average steps, best day, total and average sleep
  （总步数、日均步数、步数最多的一天、总睡眠时长、日均睡眠时长）
- Days meeting a daily step goal, default 10000 （达标天数，默认目标 10000 步）
- Steps trend: first half of the recorded days vs second half, labelled
  `rising` / `steady` / `falling` （趋势：前半段与后半段日均步数对比）
- Skips the header, blank lines, `#` comments and malformed rows
  （跳过表头、空行、`#` 注释行和格式错误的行）

## Input format / 输入格式

```csv
date,steps,sleep_hours
2026-11-26,2524,7.5
2026-11-27,4281,6.8
```

`sleep_hours` is a decimal number of hours: `7.5` means 7 hours 30 minutes.
`sleep_hours` 是小时数（小数），`7.5` 表示 7 小时 30 分钟。

## How to run / 运行方法

```sh
# After the MoonBit toolchain is installed (see SETUP_STATUS.md):
moon test
moon run main -- example/daily.csv
moon run main -- example/daily.csv 8000
moon run main -- --help
```

The first argument is the CSV file, the optional second argument is the
daily step goal (default `10000`).
第一个参数是 CSV 文件路径，第二个可选参数是每日步数目标（默认 `10000`）。

## Example / 示例

Input: `example/daily.csv` (7 days, 2026-11-26 to 2026-12-02; the step
counts are the author's real Health Connect totals for those days, the
sleep hours are example values).

Expected output:

```text
Days: 7
Total steps: 63862
Average steps per day: 9123.142857142857
Best day: 2026-11-29 (18145 steps)
Total sleep: 50.2 hours
Average sleep per day: 7.171428571428572 hours
Days meeting the 10000-step goal: 3

Steps trend (first half vs second half): rising
First-half average steps: 5167.666666666667
Second-half average steps: 12089.75
```

## Tests / 测试

```sh
moon test
```

`lib/steps_test.mbt` covers: parsing a normal row, skipping the header /
blank lines / comments, rejecting malformed rows, CSV order, summary
totals and goal days, the empty-input case, range-average clamping, and
the trend labels.

## Project layout / 目录结构

```text
.
├── README.md                  # this file
├── LICENSE                    # MIT
├── moon.mod.json              # module: yanzu/steps-sleep-summary (see note below)
├── SETUP_STATUS.md            # toolchain / build status
├── example/
│   └── daily.csv              # runnable example input
├── lib/
│   ├── moon.pkg.json
│   ├── steps.mbt              # parsing + statistics (all testable logic)
│   └── steps_test.mbt         # black-box tests
└── main/
    ├── moon.pkg.json          # is-main package
    └── main.mbt               # CLI: arguments, file reading, printing
```

## Notes before publishing / 发布前注意

- The module name in `moon.mod.json` is currently
  `yanzu/steps-sleep-summary`. When the public GitHub repo is created,
  replace `yanzu` with the author's GitHub ID and set the `repository`
  field to the repo URL.
  `moon.mod.json` 里的模块名目前是 `yanzu/steps-sleep-summary`，建公开
  GitHub 仓库时把 `yanzu` 换成作者的 GitHub ID，并填好 `repository`。
- The `moonbitlang/x` file-system dependency used by `main` must be added
  after the toolchain is installed (`moon add moonbitlang/x`, then
  `moon update`); `moon.mod.json` currently has no pinned dependency
  versions, so they are resolved at that point.
  `main` 用到的 `moonbitlang/x` 文件读写依赖，需在装好工具链后添加，
  届时再解析版本。
- The LICENSE copyright holder is a placeholder until the GitHub ID is
  known. LICENSE 里的版权人目前是占位符，等 GitHub ID 确定后再填。

## License / 许可

MIT — see `LICENSE`.
