// Ported from QuantLib v1.44 `ql/time/period.hpp`.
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
//
// Ported from QuantLib v1.44 `ql/time/timeunit.hpp`.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2006 Katiuscia Manzoni
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006 StatPro Italia srl

///|
#derive(Eq, Debug)
pub(all) enum TimeUnit {
  Days
  Weeks
  Months
  Years
}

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
fn Period::day_bounds(self : Period) -> (Int64, Int64) {
  let length = self.length.to_int64()
  let (shortest, longest) = match self.units {
    Days => (length, length)
    Weeks => (7L * length, 7L * length)
    Months => (28L * length, 31L * length)
    Years => (365L * length, 366L * length)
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
