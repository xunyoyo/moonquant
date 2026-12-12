// Output helpers that reproduce the C++ stream formatting used by FRA.cpp:
//   io::rate(x)            -> fixed, 6 decimals, value * 100, then " %"
//   operator<<(InterestRate) -> io::rate + day counter name + compounding
//   operator<<(double)     -> default stream format, i.e. %g with 6
//                             significant digits

///|
fn pad_left(s : String, width : Int32, ch : Char) -> String {
  let mut out = s
  while out.length() < width {
    out = "\{ch}" + out
  }
  out
}

///|
/// printf("%.<decimals>f", x) for moderate magnitudes (|x| < 9e12).
fn fmt_fixed(x : Double, decimals : Int32) -> String {
  let mut scale = 1.0
  for _ in 0..<decimals {
    scale = scale * 10.0
  }
  let neg = x < 0.0
  let ax = if neg { -x } else { x }
  let scaled = (ax * scale).round().to_int64()
  let s = scaled.to_string()
  let digits = pad_left(s, decimals + 1, '0')
  let split = digits.length() - decimals
  let int_part = digits[:split].to_owned()
  let frac_part = digits[split:].to_owned()
  let body = if decimals == 0 { int_part } else { int_part + "." + frac_part }
  // C++ prints "-0.000000" for tiny negatives, keep that behaviour
  if neg {
    "-" + body
  } else {
    body
  }
}

///|
/// `io::rate(x)`: "3.000000 %".
fn fmt_rate(x : Double) -> String {
  fmt_fixed(x * 100.0, 6) + " %"
}

///|
fn strip_zeros(s : String) -> String {
  let mut end = s.length()
  while end > 0 && s[end - 1] == '0' {
    end = end - 1
  }
  s[:end].to_owned()
}

///|
/// C++ `os << double` with default flags: printf("%g") with 6 significant
/// digits.
fn fmt_g(x : Double) -> String {
  if x == 0.0 {
    return if 1.0 / x < 0.0 { "-0" } else { "0" }
  }
  let neg = x < 0.0
  let mut v = if neg { -x } else { x }
  let mut e = 0
  while v >= 10.0 {
    v = v / 10.0
    e = e + 1
  }
  while v < 1.0 {
    v = v * 10.0
    e = e - 1
  }
  let mut m = (v * 100000.0).round().to_int64()
  if m >= 1000000L {
    m = 100000L
    e = e + 1
  }
  let d = m.to_string() // exactly 6 digits
  let body = if e < -4 || e >= 6 {
    let frac = strip_zeros(d[1:].to_owned())
    let lead = d[:1].to_owned()
    let mant = if frac.length() == 0 { lead } else { lead + "." + frac }
    let ae = if e < 0 { -e } else { e }
    mant +
    "e" +
    (if e < 0 { "-" } else { "+" }) +
    pad_left(ae.to_string(), 2, '0')
  } else if e >= 0 {
    let int_part = d[:e + 1].to_owned()
    let frac = strip_zeros(d[e + 1:].to_owned())
    if frac.length() == 0 {
      int_part
    } else {
      int_part + "." + frac
    }
  } else {
    let zeros = pad_left("", -e - 1, '0')
    "0." + zeros + strip_zeros(d)
  }
  if neg {
    "-" + body
  } else {
    body
  }
}

///|
/// `operator<<(ostream&, const InterestRate&)` for the simple-compounding
/// case that FRA.cpp prints.
fn fmt_interest_rate(r : @curvebase.InterestRate) -> String raise {
  let tail = match r.compounding() {
    Simple => "simple compounding"
    c => "\{c} compounding"
  }
  "\{fmt_rate(r.rate())} \{r.day_counter().name()} \{tail}"
}
