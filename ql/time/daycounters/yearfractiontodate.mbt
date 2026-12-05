// Ported from QuantLib v1.44 ql/time/daycounters/yearfractiontodate.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/yearfractiontodate.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2023 Klaus Spanderen
// Copyright (C) 2023, 2026 Klaus Spanderen

///|
/// Returns the input date at the default day-level resolution.
pub fn round_to_day_start(date : @time.Date) -> @time.Date {
  // D0047: QuantLib's default configuration disables QL_HIGH_RESOLUTION_DATE.
  date
}

///|
fn rounded_day_offset(days : Double) -> Int32 raise @base.QlError {
  // C++ round rounds half-integers away from zero.
  let magnitude = @core_math.round(days.abs())
  let rounded = if days < 0.0 { -magnitude } else { magnitude }
  @base.ql_require(
    rounded >= @base.QL_MIN_INTEGER.to_double() &&
    rounded <= @base.QL_MAX_INTEGER.to_double(),
    "rounded day offset is out of integer range",
  )
  rounded.to_int()
}

///|
/// Approximates the inverse of the day counter at day-level resolution.
pub fn year_fraction_to_date(
  day_counter : @time.DayCounter,
  reference_date : @time.Date,
  t : Double,
) -> @time.Date raise @base.QlError {
  let mut guess_date = reference_date.add_days(rounded_day_offset(t * 365.25))
  let mut guess_time = day_counter.year_fraction(reference_date, guess_date)
  guess_date = guess_date.add_days(
    rounded_day_offset((t - guess_time) * 365.25),
  )
  guess_time = day_counter.year_fraction(reference_date, guess_date)
  if @ql_math.close_enough(guess_time, t) {
    return guess_date
  }

  // Use the sign bit as std::copysign does, including signed zero.
  let direction = if (t - guess_time).reinterpret_as_uint64() >> 63 == 0UL {
    1
  } else {
    -1
  }
  let comp_t = t + direction.to_double() * 500.0 * @base.QL_EPSILON
  for unit in [@time.Years, @time.Months, @time.Days] {
    let step = @time.Period::new(direction, unit)
    while true {
      let next_date = guess_date.add_period(step)
      let next_time = day_counter.year_fraction(reference_date, next_date)
      if direction.to_double() * (next_time - comp_t) < 0.0 {
        guess_date = next_date
      } else {
        break
      }
    }
  }

  guess_time = day_counter.year_fraction(reference_date, guess_date)
  if @ql_math.close_enough(guess_time, t) {
    return guess_date
  }
  let next_date = guess_date.add_days(direction)
  let next_time = day_counter.year_fraction(reference_date, next_date)
  if (next_time - comp_t).abs() > (guess_time - comp_t).abs() {
    guess_date
  } else {
    next_date
  }
}
