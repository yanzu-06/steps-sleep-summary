///|
/// Command-line entry point.
///
/// The CLI only parses arguments, reads the file and picks a renderer.
/// All parsing, statistics and formatting live in the library packages,
/// where they can be tested directly.

///|
/// How the report should be rendered.
#derive(Debug, Eq)
pub enum OutputFormat {
  Text
  Json
  Markdown
}

///|
/// Everything the CLI was asked to do.
#derive(Debug, Eq)
pub struct Options {
  path : String
  goal : Int
  format : OutputFormat
  chart : Bool
  records_only : Bool
}

///|
fn usage() -> String {
  "steps-sleep-summary - summarise daily steps and sleep from a CSV file\n" +
  "\n" +
  "Usage:\n" +
  "  steps-sleep-summary <csv-file> [options]\n" +
  "\n" +
  "Options:\n" +
  "  --goal <n>      daily step goal, default 10000\n" +
  "  --format <fmt>  text (default), json or markdown\n" +
  "  --chart         include a per-day bar chart in text output\n" +
  "  --records       print the parsed daily records as JSON and exit\n" +
  "  -h, --help      show this help\n" +
  "\n" +
  "Input:\n" +
  "  A CSV with date, steps and sleep hours. The header is optional and\n" +
  "  may name its columns in any order; , ; tab and | are all detected.\n" +
  "\n" +
  "Exit codes:\n" +
  "  0 success   1 unreadable file   2 bad arguments   3 no usable rows\n" +
  "\n" +
  "Examples:\n" +
  "  steps-sleep-summary example/daily.csv\n" +
  "  steps-sleep-summary example/daily.csv --goal 8000 --chart\n" +
  "  steps-sleep-summary example/daily.csv --format json\n"
}

///|
/// A problem with the command line, carrying the exit code to use.
/// An empty message means the user asked for help.
#derive(Debug, Eq)
pub struct UsageError {
  message : String
}

///|
fn parse_format(name : String) -> OutputFormat? {
  match name {
    "text" => Some(OutputFormat::Text)
    "json" => Some(OutputFormat::Json)
    "markdown" | "md" => Some(OutputFormat::Markdown)
    _ => None
  }
}

///|
/// Parse the argument vector, excluding the program name.
pub fn parse_args(args : Array[String]) -> Result[Options, UsageError] {
  let mut path = ""
  let mut goal = 10000
  let mut format = OutputFormat::Text
  let mut chart = false
  let mut records_only = false
  let mut i = 0
  while i < args.length() {
    let arg = args[i]
    if arg == "-h" || arg == "--help" {
      return Err({ message: "" })
    } else if arg == "--chart" {
      chart = true
    } else if arg == "--records" {
      records_only = true
    } else if arg == "--goal" {
      if i + 1 >= args.length() {
        return Err({ message: "--goal needs a value" })
      }
      i += 1
      let parsed = @string.parse_int(args[i]) catch {
        _ =>
          return Err({ message: "--goal must be a whole number, got '\{args[i]}'" })
      }
      if parsed <= 0 {
        return Err({ message: "--goal must be positive, got \{parsed}" })
      }
      goal = parsed
    } else if arg == "--format" {
      if i + 1 >= args.length() {
        return Err({ message: "--format needs a value" })
      }
      i += 1
      match parse_format(args[i]) {
        Some(found) => format = found
        None =>
          return Err(
            { message: "--format must be text, json or markdown, got '\{args[i]}'" },
          )
      }
    } else if arg.has_prefix("-") {
      return Err({ message: "unknown option '\{arg}'" })
    } else if path.length() == 0 {
      path = arg
    } else {
      return Err({ message: "unexpected extra argument '\{arg}'" })
    }
    i += 1
  }
  if path.length() == 0 {
    return Err({ message: "no input file given" })
  }
  Ok({ path, goal, format, chart, records_only })
}

///|
fn main {
  let all = @env.args()
  let args : Array[String] = []
  let mut i = 1
  while i < all.length() {
    args.push(all[i])
    i += 1
  }
  if args.length() == 0 {
    println(usage())
    return
  }
  let options = match parse_args(args) {
    Ok(parsed) => parsed
    Err(error) => {
      if error.message.length() == 0 {
        println(usage())
        return
      }
      println("error: \{error.message}")
      println("")
      println(usage())
      @env.exit(2)
      return
    }
  }
  let text = @fs.read_file_to_string(options.path) catch {
    _ => {
      println("error: could not read '\{options.path}'")
      @env.exit(1)
      return
    }
  }
  let parsed = @health.ingest(text)
  if options.records_only {
    println(@report.records_to_json(parsed.records))
    return
  }
  let report = @report.build(
    parsed.records,
    parsed.rejected,
    options.path,
    options.goal,
  )
  match options.format {
    OutputFormat::Json => println(@report.to_json(report))
    OutputFormat::Markdown => println(@report.to_markdown(report))
    OutputFormat::Text =>
      println(@report.to_text(report, show_chart=options.chart))
  }
  if parsed.records.length() == 0 {
    @env.exit(3)
  }
}
