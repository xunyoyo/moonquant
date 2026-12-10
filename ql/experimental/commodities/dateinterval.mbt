// Ported from QuantLib v1.44 ql/experimental/commodities/dateinterval.hpp.
// Ported from QuantLib v1.44 ql/experimental/commodities/dateinterval.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 J. Erik Radmall

///|
pub struct DateInterval {
  start_date : @time.Date
  end_date : @time.Date
}

///|
pub fn DateInterval::new(
  start_date? : @time.Date,
  end_date? : @time.Date,
) -> DateInterval raise @base.QlError {
  match (start_date, end_date) {
    (None, None) => DateInterval::empty()
    (Some(start_date), Some(end_date)) => {
      @base.ql_require(end_date >= start_date, "end date must be >= start date")
      { start_date, end_date, }
    }
    _ => @base.ql_fail("both date interval endpoints must be provided")
  }
}

///|
pub fn DateInterval::empty() -> DateInterval {
  { start_date: @base.null(), end_date: @base.null(), }
}

///|
pub fn DateInterval::start_date(self : DateInterval) -> @time.Date {
  self.start_date
}

///|
pub fn DateInterval::end_date(self : DateInterval) -> @time.Date {
  self.end_date
}

///|
pub fn DateInterval::is_date_between(
  self : DateInterval,
  date : @time.Date,
  include_first~ : Bool = true,
  include_last~ : Bool = true,
) -> Bool {
  if include_first && !(date >= self.start_date) {
    return false
  } else if !(date > self.start_date) {
    return false
  }
  if include_last && !(date <= self.end_date) {
    return false
  } else if !(date < self.end_date) {
    return false
  }
  true
}

///|
pub fn DateInterval::intersection(
  self : DateInterval,
  other : DateInterval,
) -> DateInterval {
  if (self.start_date < other.start_date && self.end_date < other.start_date) ||
    (self.start_date > other.end_date && self.end_date > other.end_date) {
    return DateInterval::empty()
  }
  let start_date = if self.start_date > other.start_date {
    self.start_date
  } else {
    other.start_date
  }
  let end_date = if self.end_date < other.end_date {
    self.end_date
  } else {
    other.end_date
  }
  { start_date, end_date, }
}

///|
pub impl Eq for DateInterval with fn equal(self, other) {
  self.start_date == other.start_date && self.end_date == other.end_date
}

///|
pub impl Show for DateInterval with fn output(self, out) {
  if @base.is_null(self.start_date) || @base.is_null(self.end_date) {
    out.write_string("Null<DateInterval>()")
  } else {
    out.write_string("\{self.start_date} to \{self.end_date}")
  }
}
