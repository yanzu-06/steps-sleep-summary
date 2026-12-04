///|
/// Whole-period summary statistics.
///
/// Compared with a plain average this adds the median and the standard
/// deviation, which is what tells "a steady 9000 steps a day" apart
/// from "two huge hikes and five days on the sofa". Streaks are counted
/// on consecutive calendar days, so a gap in the data breaks a streak
/// rather than quietly extending it.

///|
#derive(Debug)
pub struct Summary {
  total_days : Int
  total_steps : Int
  average_steps : Double
  median_steps : Double
  stdev_steps : Double
  best_date : String
  best_steps : Int
  quietest_date : String
  quietest_steps : Int
  total_sleep_hours : Double
  average_sleep_hours : Double
  median_sleep_hours : Double
  /// Standard deviation of sleep duration: lower means more regular.
  sleep_variability : Double
  days_meeting_goal : Int
  /// Share of recorded days meeting the goal, in percent.
  goal_rate : Double
  step_goal : Int
  /// Longest run of consecutive calendar days meeting the goal.
  longest_streak : Int
  /// The streak that ends on the last recorded day.
  current_streak : Int
}

///|
fn is_meeting(record : DailyRecord, goal : Int) -> Bool {
  record.steps >= goal
}

///|
/// Longest and final runs of goal-meeting, gap-aware.
fn streaks(records : Array[DailyRecord], goal : Int) -> (Int, Int) {
  let mut longest = 0
  let mut run = 0
  let mut previous_days = 0
  let mut has_previous = false
  for record in records {
    let days = match parse_date(record.date) {
      Some(date) => days_from_civil(date)
      None => 0
    }
    let consecutive = has_previous && days == previous_days + 1
    if is_meeting(record, goal) {
      run = if consecutive { run + 1 } else { 1 }
      if run > longest {
        longest = run
      }
    } else {
      run = 0
    }
    previous_days = days
    has_previous = true
  }
  (longest, run)
}

///|
/// Summarise records against a daily step goal. Empty input yields zeros
/// and empty dates rather than a placeholder best day.
pub fn summarize(records : Array[DailyRecord], step_goal : Int) -> Summary {
  let steps = steps_series(records)
  let sleep = sleep_series(records)
  let n = records.length()
  if n == 0 {
    return {
      total_days: 0,
      total_steps: 0,
      average_steps: 0.0,
      median_steps: 0.0,
      stdev_steps: 0.0,
      best_date: "",
      best_steps: 0,
      quietest_date: "",
      quietest_steps: 0,
      total_sleep_hours: 0.0,
      average_sleep_hours: 0.0,
      median_sleep_hours: 0.0,
      sleep_variability: 0.0,
      days_meeting_goal: 0,
      goal_rate: 0.0,
      step_goal,
      longest_streak: 0,
      current_streak: 0,
    }
  }
  let mut total_steps = 0
  let mut total_sleep = 0.0
  let mut best = records[0]
  let mut quietest = records[0]
  let mut meeting = 0
  for record in records {
    total_steps += record.steps
    total_sleep += record.sleep_hours
    if record.steps > best.steps {
      best = record
    }
    if record.steps < quietest.steps {
      quietest = record
    }
    if is_meeting(record, step_goal) {
      meeting += 1
    }
  }
  let (longest, current) = streaks(records, step_goal)
  {
    total_days: n,
    total_steps,
    average_steps: @stats.mean(steps),
    median_steps: @stats.median(steps),
    stdev_steps: @stats.stdev(steps),
    best_date: best.date,
    best_steps: best.steps,
    quietest_date: quietest.date,
    quietest_steps: quietest.steps,
    total_sleep_hours: total_sleep,
    average_sleep_hours: @stats.mean(sleep),
    median_sleep_hours: @stats.median(sleep),
    sleep_variability: @stats.stdev(sleep),
    days_meeting_goal: meeting,
    goal_rate: meeting.to_double() / n.to_double() * 100.0,
    step_goal,
    longest_streak: longest,
    current_streak: current,
  }
}
