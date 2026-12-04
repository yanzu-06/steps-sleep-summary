///|
/// Steps & sleep summary CLI.
///
/// Usage:
///   moon run main -- example/daily.csv
///   moon run main -- example/daily.csv 8000
///   moon run main -- --help
///
/// The first argument is the CSV file to read, the optional second
/// argument is the daily step goal (default 10000). The CSV format is
/// documented in `lib/steps.mbt` and `README.md`.

///|
fn print_usage() -> Unit {
  println(
    "steps-sleep-summary - summarise daily steps and sleep from a CSV file",
  )
  println("")
  println("Usage:")
  println("  moon run main -- <csv-file> [step-goal]")
  println("")
  println("Arguments:")
  println(
    "  <csv-file>   Path to a CSV file with columns date,steps,sleep_hours",
  )
  println("  [step-goal]  Daily step goal, default 10000")
  println("")
  println("Example:")
  println("  moon run main -- example/daily.csv 10000")
}

///|
fn main {
  let args = @env.args()
  if args.length() < 2 {
    print_usage()
    return
  }
  let first = args[1]
  if first == "-h" || first == "--help" {
    print_usage()
    return
  }
  let step_goal : Int32 = if args.length() > 2 {
    @string.parse_int(args[2]) catch {
      _ => 10000
    }
  } else {
    10000
  }
  let text = @fs.read_file_to_string(first) catch {
    _ => {
      println("Error: could not read file: \{first}")
      return
    }
  }
  let records = @lib.parse_csv(text)
  if records.length() == 0 {
    println("No valid daily records found in \{first}.")
    println("Expected columns: date,steps,sleep_hours")
    return
  }
  let summary = @lib.summarize(records, step_goal)
  println(@lib.format_summary(summary))
  // Trend: compare the first half of the recorded days with the
  // second half, so a short example still shows a direction.
  let half = records.length() / 2
  let first_avg = @lib.average_steps_in_range(records, 0, half)
  let second_avg = @lib.average_steps_in_range(records, half, records.length())
  println(
    "Steps trend (first half vs second half): \{@lib.trend_label(first_avg, second_avg)}",
  )
  println("First-half average steps: \{first_avg}")
  println("Second-half average steps: \{second_avg}")
}
