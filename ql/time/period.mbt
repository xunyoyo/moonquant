// Ported from QuantLib v1.44 ql/time/period.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
//
// Ported from QuantLib v1.44 ql/time/period.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007, 2008, 2014 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2008 StatPro Italia srl
// Copyright (C) 2014 Paolo Mazzocchi

///|
/// A length and a time unit. Use `copy` before mutating a shared period.
#derive(Debug)
struct Period {
  mut length : Int32
  mut units : TimeUnit
}

///|
/// Compares periods using exact conversions within months/years and days/weeks.
/// Zero periods compare equal across all units. Use `equal_checked` to detect
/// comparisons between units whose ranges of days overlap.
pub impl Eq for Period with fn equal(self, other) {
  if self.length == 0 || other.length == 0 {
    return self.length == other.length
  }
  let left = self.length.to_int64()
  let right = other.length.to_int64()
  match (self.units, other.units) {
    (Days, Weeks) => left == right * 7L
    (Weeks, Days) => left * 7L == right
    (Months, Years) => left == right * 12L
    (Years, Months) => left * 12L == right
    (left_unit, right_unit) => left_unit == right_unit && left == right
  }
}

///|
fn Period::day_bounds(self : Period) -> (Int64, Int64) raise @base.QlError {
  let length = self.length.to_int64()
  let (shortest, longest) = match self.units {
    Days => (length, length)
    Weeks => (7L * length, 7L * length)
    Months => (28L * length, 31L * length)
    Years => (365L * length, 366L * length)
    _ => unknown_period_unit(self.units)
  }
  if length < 0L {
    (longest, shortest)
  } else {
    (shortest, longest)
  }
}

///|
/// Compares periods as QuantLib does. Raises if overlapping ranges of days
/// make the comparison undecidable.
pub fn Period::equal_checked(
  self : Period,
  other : Period,
) -> Bool raise @base.QlError {
  !(self.less_than(other) || other.less_than(self))
}

///|
/// Returns whether this period is shorter, raising when calendar units overlap.
pub fn Period::less_than(
  self : Period,
  other : Period,
) -> Bool raise @base.QlError {
  if self.length == 0 {
    return other.length > 0
  }
  if other.length == 0 {
    return self.length < 0
  }
  if self.units == other.units {
    return self.length < other.length
  }
  let left = self.length.to_int64()
  let right = other.length.to_int64()
  match (self.units, other.units) {
    (Months, Years) => left < 12L * right
    (Years, Months) => 12L * left < right
    (Days, Weeks) => left < 7L * right
    (Weeks, Days) => 7L * left < right
    _ => {
      let (left_min, left_max) = self.day_bounds()
      let (right_min, right_max) = other.day_bounds()
      if left_max < right_min {
        true
      } else if left_min > right_max {
        false
      } else {
        @base.ql_fail(
          "undecidable comparison between \{self.format_short()} and \{other.format_short()}",
        )
      }
    }
  }
}

///|
pub fn Period::greater_than(
  self : Period,
  other : Period,
) -> Bool raise @base.QlError {
  other.less_than(self)
}

///|
pub fn Period::less_equal(
  self : Period,
  other : Period,
) -> Bool raise @base.QlError {
  !self.greater_than(other)
}

///|
pub fn Period::greater_equal(
  self : Period,
  other : Period,
) -> Bool raise @base.QlError {
  !self.less_than(other)
}

///|
pub fn Period::new(length : Int32, units : TimeUnit) -> Period {
  { length, units, }
}

///|
pub impl Default for Period with fn default() {
  Period::new(0, Days)
}

///|
/// Copies a period so it can be changed independently.
pub fn Period::copy(self : Period) -> Period {
  Period::new(self.length, self.units)
}

///|
pub fn Period::length(self : Period) -> Int32 {
  self.length
}

///|
pub fn Period::units(self : Period) -> TimeUnit {
  self.units
}

///|
/// Constructs the canonical period represented by a QuantLib frequency.
pub fn Period::from_frequency(
  frequency : Frequency,
) -> Period raise @base.QlError {
  match frequency {
    NoFrequency => Default::default()
    Once => Period::new(0, Years)
    Annual => Period::new(1, Years)
    Semiannual | EveryFourthMonth | Quarterly | Bimonthly | Monthly =>
      Period::new(12 / frequency.to_int(), Months)
    EveryFourthWeek | Biweekly | Weekly =>
      Period::new(52 / frequency.to_int(), Weeks)
    Daily => Period::new(1, Days)
    OtherFrequency => @base.ql_fail("unknown frequency")
  }
}

///|
/// Computes the schedule frequency represented by this period.
pub fn Period::frequency(self : Period) -> Frequency raise @base.QlError {
  let count = self.length.to_int64().abs()
  if count == 0 {
    return if self.units == Years { Once } else { NoFrequency }
  }
  match self.units {
    Years => if count == 1 { Annual } else { OtherFrequency }
    Months =>
      if count <= 12L && 12L % count == 0L {
        Frequency::from_int((12L / count).to_int())
      } else {
        OtherFrequency
      }
    Weeks =>
      match count {
        1 => Weekly
        2 => Biweekly
        4 => EveryFourthWeek
        _ => OtherFrequency
      }
    Days => if count == 1 { Daily } else { OtherFrequency }
    _ => unknown_period_unit(self.units)
  }
}

///|
/// Normalizes whole years and weeks and maps every zero period to days.
pub fn Period::normalize(self : Period) -> Unit raise @base.QlError {
  if self.length == 0 {
    self.units = Days
  } else {
    match self.units {
      Months if self.length % 12 == 0 => {
        self.length = self.length / 12
        self.units = Years
      }
      Days if self.length % 7 == 0 => {
        self.length = self.length / 7
        self.units = Weeks
      }
      Months | Days | Weeks | Years => ()
      _ => unknown_period_unit(self.units)
    }
  }
}

///|
pub fn Period::normalized(self : Period) -> Period raise @base.QlError {
  let result = self.copy()
  result.normalize()
  result
}

///|
pub fn years(period : Period) -> Double raise @base.QlError {
  if period.length == 0 {
    return 0.0
  }
  match period.units {
    Months => period.length.to_double() / 12.0
    Years => period.length.to_double()
    Days => @base.ql_fail("cannot convert Days into Years")
    Weeks => @base.ql_fail("cannot convert Weeks into Years")
    _ => unknown_period_unit(period.units)
  }
}

///|
pub fn months(period : Period) -> Double raise @base.QlError {
  if period.length == 0 {
    return 0.0
  }
  match period.units {
    Months => period.length.to_double()
    Years => period.length.to_double() * 12.0
    Days => @base.ql_fail("cannot convert Days into Months")
    Weeks => @base.ql_fail("cannot convert Weeks into Months")
    _ => unknown_period_unit(period.units)
  }
}

///|
pub fn weeks(period : Period) -> Double raise @base.QlError {
  if period.length == 0 {
    return 0.0
  }
  match period.units {
    Days => period.length.to_double() / 7.0
    Weeks => period.length.to_double()
    Months => @base.ql_fail("cannot convert Months into Weeks")
    Years => @base.ql_fail("cannot convert Years into Weeks")
    _ => unknown_period_unit(period.units)
  }
}

///|
pub fn days(period : Period) -> Double raise @base.QlError {
  if period.length == 0 {
    return 0.0
  }
  match period.units {
    Days => period.length.to_double()
    Weeks => period.length.to_double() * 7.0
    Months => @base.ql_fail("cannot convert Months into Days")
    Years => @base.ql_fail("cannot convert Years into Days")
    _ => unknown_period_unit(period.units)
  }
}

///|
/// Adds periods, preserving QuantLib's unit conversions and addition errors.
pub fn Period::add_checked(
  left : Period,
  right : Period,
) -> Period raise @base.QlError {
  if left.length == 0 {
    return right.copy()
  }
  if left.units == right.units {
    return Period::new(left.length + right.length, left.units)
  }
  match (left.units, right.units) {
    (Years, Months) => Period::new(left.length * 12 + right.length, Months)
    (Months, Years) => Period::new(left.length + right.length * 12, Months)
    (Weeks, Days) => Period::new(left.length * 7 + right.length, Days)
    (Days, Weeks) => Period::new(left.length + right.length * 7, Days)
    (Years | Months, Weeks | Days) | (Weeks | Days, Years | Months) => {
      if right.length != 0 {
        @base.ql_require(
          false,
          "impossible addition between \{left.format_short()} and \{right.format_short()}",
        )
      }
      left.copy()
    }
    (Years | Months | Weeks | Days, unit) => unknown_period_unit(unit)
    (unit, _) => unknown_period_unit(unit)
  }
}

///|
pub fn Period::sub_checked(
  self : Period,
  other : Period,
) -> Period raise @base.QlError {
  self.add_checked(-other)
}

///|
pub impl Neg for Period with fn neg(self) {
  Period::new(-self.length, self.units)
}

///|
pub fn Period::add_assign(
  self : Period,
  other : Period,
) -> Unit raise @base.QlError {
  let sum = self.add_checked(other)
  self.length = sum.length
  self.units = sum.units
}

///|
pub fn Period::sub_assign(
  self : Period,
  other : Period,
) -> Unit raise @base.QlError {
  self.add_assign(-other)
}

///|
/// Scales the length by an integer while keeping the unit.
pub fn Period::multiply(period : Period, factor : Int32) -> Period {
  Period::new(period.length * factor, period.units)
}

///|
pub fn Period::mul_assign(self : Period, factor : Int32) -> Unit {
  self.length = self.length * factor
}

///|
pub fn Period::divide(
  period : Period,
  divisor : Int32,
) -> Period raise @base.QlError {
  @base.ql_require(divisor != 0, "cannot be divided by zero")
  if period.length % divisor == 0 {
    return Period::new(period.length / divisor, period.units)
  }
  let (length, units) = match period.units {
    Years => (period.length * 12, Months)
    Weeks => (period.length * 7, Days)
    _ => (period.length, period.units)
  }
  if length % divisor != 0 {
    @base.ql_require(
      false,
      "\{period.format_short()} cannot be divided by \{divisor}",
    )
  }
  Period::new(length / divisor, units)
}

///|
pub fn Period::div_assign(
  self : Period,
  divisor : Int32,
) -> Unit raise @base.QlError {
  let quotient = self.divide(divisor)
  self.length = quotient.length
  self.units = quotient.units
}

///|
pub(all) struct LongPeriodHolder {
  mut p : Period
}

///|
pub(all) struct ShortPeriodHolder {
  mut p : Period
}

///|
pub fn long_period(period : Period) -> LongPeriodHolder {
  { p: period.copy(), }
}

///|
pub fn short_period(period : Period) -> ShortPeriodHolder {
  { p: period.copy(), }
}

///|
/// Formats this holder. Raises for intraday units.
pub fn LongPeriodHolder::format(
  self : LongPeriodHolder,
) -> String raise @base.QlError {
  let unit = match self.p.units {
    Days => "day"
    Weeks => "week"
    Months => "month"
    Years => "year"
    _ => unknown_period_unit(self.p.units)
  }
  let length = self.p.length
  let plural = if length == 1 { "" } else { "s" }
  "\{length} \{unit}\{plural}"
}

///|
/// Formats this holder. Raises for milliseconds and microseconds.
pub fn ShortPeriodHolder::format(
  self : ShortPeriodHolder,
) -> String raise @base.QlError {
  self.p.format_short()
}

///|
/// Formats a period using QuantLib's short-period stream representation.
/// Raises for milliseconds and microseconds.
pub fn Period::format_short(self : Period) -> String raise @base.QlError {
  let length = self.length
  match self.units {
    Hours => "\{length}h"
    Minutes => "\{length}m"
    Seconds => "\{length}s"
    Days => "\{length}D"
    Weeks => "\{length}W"
    Months => "\{length}M"
    Years => "\{length}Y"
    Milliseconds | Microseconds => unknown_period_unit(self.units)
  }
}

///|
fn TimeUnit::to_int(self : TimeUnit) -> Int32 {
  match self {
    Days => 0
    Weeks => 1
    Months => 2
    Years => 3
    Hours => 4
    Minutes => 5
    Seconds => 6
    Milliseconds => 7
    Microseconds => 8
  }
}

///|
fn[T] unknown_period_unit(unit : TimeUnit) -> T raise @base.QlError {
  @base.ql_fail("unknown time unit (\{unit.to_int()})")
}
