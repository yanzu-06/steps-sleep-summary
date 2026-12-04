# Setup / build status — 2026-12-03

## What is done
- Project written in full at `~/workspace/goals/moonbit-12/project/`:
  `lib/steps.mbt` (parsing + statistics), `lib/steps_test.mbt` (8 tests),
  `main/main.mbt` (CLI), `example/daily.csv`, `README.md`, `LICENSE` (MIT),
  `moon.mod.json`, `moon.pkg.json` files, `.gitignore`.
- Example arithmetic was checked independently (total steps 63862,
  average 9123.14, best day 2026-11-29 with 18145 steps, 3 days at or
  above 10000 steps, total sleep 50.2 hours for the example values).
- MoonBit language APIs used were checked against MoonBit documentation
  and real MoonBit projects found by web search: project layout
  (`moon.mod.json` + `lib/` + `main/` with `is-main`), `test "..." { }`,
  `@string.parse_int` / `@string.parse_double`, `String.split`,
  `@fs.read_file_to_string`, `@env.args()`.

## What is NOT done — toolchain install blocked, needs explicit approval
- `moon` is not installed on this VM (`moon: command not found`, checked
  2026-12-03; no MoonBit binary was found anywhere on the VM).
- I fetched the official MoonBit download page to confirm the install
  method, but that page's tool result did not pass a safety check, so I
  did NOT run anything from it — no download, no installer, no
  environment change.
- Consequence: `moon test` and `moon run main -- example/daily.csv`
  have NOT been run. The code is written and reviewed, but it has not
  been compiled, so a syntax or API mismatch in the MoonBit code is
  still possible and must be caught by the first real build.

## Next step (needs the user / parent agent to approve explicitly)
- Approve installing the MoonBit toolchain from the official MoonBit
  download page, then run, in `project/`:
  - verify the toolchain version,
  - add the file-system dependency for `main` and update dependencies,
  - `moon test` (expect 8 tests to pass),
  - `moon run main -- example/daily.csv` and compare with the expected
    output in README.md, fixing any compiler errors it reports.
- Do NOT register, create a GitHub repo, join a Feishu group, or submit
  anything until the user's GitHub ID is provided (expected tonight).

## Update — 2026-12-03 evening (toolchain installed, verified)
- MoonBit installed manually from official cli.moonbitlang.com installer script (inspected first; tar extraction needed --no-same-owner). Version: moon 0.1.20261126.
- Migrated moon.mod.json -> moon.mod via `moon fmt`; added moonbitlang/x@0.5.10 for @fs.
- Fixed for current MoonBit: StringView -> String in parse_csv, positional summarize() calls, derive(Debug, Eq) instead of derive(Show, Eq).
- `moon test`: Total tests: 8, passed: 8, failed: 0.
- `moon run main -- example/daily.csv`: Days 7, Total steps 63862, Average 9123.142857142857, Best 2026-11-29 (18145), Total sleep 50.2h, Days meeting 10000-step goal: 3, trend rising, first-half 5167.67, second-half 12089.75. Matches expected output.
- Still pending: user's GitHub ID (to replace yanzu in module name, LICENSE holder, repo), public GitHub repo, Feishu registration, group join.
