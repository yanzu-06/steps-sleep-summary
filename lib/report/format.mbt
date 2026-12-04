///|
/// Number formatting shared by every renderer.
///
/// MoonBit prints a `Double` with full precision, which turns a
/// perfectly good number into `9123.142857142857`. These helpers keep
/// the reports readable and, more importantly, keep the three output
/// formats showing identical figures.

///|
/// Render with exactly `digits` decimal places, rounding half away
/// from zero. Works on the scaled integer so that no floating point
/// residue leaks into the text.
pub fn fixed(value : Double, digits : Int) -> String {
  let places = if digits < 0 { 0 } else { digits }
  let mut scale = 1
  let mut i = 0
  while i < places {
    scale = scale * 10
    i += 1
  }
  let scaled = (value * scale.to_double()).round().to_int()
  let negative = scaled < 0
  let magnitude = if negative { -scaled } else { scaled }
  let whole = magnitude / scale
  let fraction = magnitude % scale
  let sign = if negative && magnitude > 0 { "-" } else { "" }
  if places == 0 {
    return sign + whole.to_string()
  }
  let mut digits_text = fraction.to_string()
  while digits_text.length() < places {
    digits_text = "0" + digits_text
  }
  sign + whole.to_string() + "." + digits_text
}

///|
/// Render a whole number with thousands separators: `63862` becomes
/// `63,862`.
pub fn thousands(value : Int) -> String {
  let negative = value < 0
  let magnitude = if negative { -value } else { value }
  let raw = magnitude.to_string()
  let out : Array[Char] = []
  let n = raw.length()
  let mut i = 0
  while i < n {
    if i > 0 && (n - i) % 3 == 0 {
      out.push(',')
    }
    out.push(raw.to_array()[i])
    i += 1
  }
  let joined = String::from_array(out)
  if negative {
    "-" + joined
  } else {
    joined
  }
}

///|
/// Render a whole number from a `Double`, with thousands separators
/// and no decimal places.
pub fn thousands_double(value : Double) -> String {
  thousands(value.round().to_int())
}

///|
/// Render a signed percentage, always showing the sign for non-zero
/// values so a change reads at a glance: `+19.7%`, `-3.0%`, `0.0%`.
pub fn signed_percent(value : Double, digits : Int) -> String {
  let rounded = (value * 10.0).round().to_int()
  if rounded == 0 {
    return fixed(0.0, digits) + "%"
  }
  let sign = if value > 0.0 { "+" } else { "" }
  sign + fixed(value, digits) + "%"
}

///|
/// Left-pad to `width` characters, counting characters not bytes.
pub fn pad_left(text : String, width : Int) -> String {
  let mut out = ""
  let mut missing = width - text.char_length()
  while missing > 0 {
    out = out + " "
    missing -= 1
  }
  out + text
}

///|
/// Right-pad to `width` characters, counting characters not bytes.
pub fn pad_right(text : String, width : Int) -> String {
  let mut out = text
  let mut missing = width - text.char_length()
  while missing > 0 {
    out = out + " "
    missing -= 1
  }
  out
}

///|
/// Render a whole number of days with the right plural.
pub fn plural(count : Int, singular : String, plural_form : String) -> String {
  if count == 1 {
    singular
  } else {
    plural_form
  }
}

///|
/// Escape a string for inclusion in JSON, including the quotes.
pub fn json_string(text : String) -> String {
  let out : Array[Char] = ['"']
  for c in text {
    match c {
      '"' => {
        out.push('\\')
        out.push('"')
      }
      '\\' => {
        out.push('\\')
        out.push('\\')
      }
      '\n' => {
        out.push('\\')
        out.push('n')
      }
      '\r' => {
        out.push('\\')
        out.push('r')
      }
      '\t' => {
        out.push('\\')
        out.push('t')
      }
      _ => out.push(c)
    }
  }
  out.push('"')
  String::from_array(out)
}
