// The Period implementation in this supporting file was originally ported
// from QuantLib v1.44 ql/time/period.hpp and ql/time/period.cpp.
// Original copyright notices are retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007, 2008 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2007 StatPro Italia srl
//
// Existing Period operations were originally ported from
// QuantLib v1.44 ql/time/period.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007, 2008, 2014 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2008 StatPro Italia srl
// Copyright (C) 2014 Paolo Mazzocchi
//

///|
#derive(Debug)
struct Period {
  length : Int32
  units : TimeUnit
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
    _ => @base.ql_fail("unknown time unit (\{self.units.to_int()})")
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
  let equal = self == other
  if self.length != 0 && other.length != 0 {
    match (self.units, other.units) {
      (Days | Weeks, Months | Years) | (Months | Years, Days | Weeks) => {
        let (left_min, left_max) = self.day_bounds()
        let (right_min, right_max) = other.day_bounds()
        if left_max >= right_min && right_max >= left_min {
          @base.ql_fail("undecidable comparison between periods")
        }
      }
      (left_unit, right_unit) if left_unit != right_unit &&
        (left_unit.is_intraday() || right_unit.is_intraday()) =>
        if left_unit.is_intraday() {
          @base.ql_fail("unknown time unit (\{left_unit.to_int()})")
        } else {
          @base.ql_fail("unknown time unit (\{right_unit.to_int()})")
        }
      _ => ()
    }
  }
  equal
}

///|
pub fn Period::new(length : Int32, units : TimeUnit) -> Period {
  { length, units, }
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
    Milliseconds | Microseconds =>
      @base.ql_fail("unknown time unit (\{self.units.to_int()})")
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
fn TimeUnit::is_intraday(self : TimeUnit) -> Bool {
  match self {
    Hours | Minutes | Seconds | Milliseconds | Microseconds => true
    _ => false
  }
}
