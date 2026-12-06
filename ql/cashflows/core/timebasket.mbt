// Ported from QuantLib v1.44 ql/cashflows/timebasket.hpp.
// Ported from QuantLib v1.44 ql/cashflows/timebasket.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Decillion Pty(Ltd)
// Copyright (C) 2003 StatPro Italia srl

///|
/// Date-keyed distribution used to aggregate cash-flow values.
pub struct TimeBasket {
  values : @sorted_map.SortedMap[@time.Date, Double]
}

///|
pub fn TimeBasket::new(
  dates~ : ArrayView[@time.Date] = [],
  values~ : ArrayView[Double] = [],
) -> TimeBasket raise @base.QlError {
  @base.ql_require(
    dates.length() == values.length(),
    "number of dates differs from number of values",
  )
  let result = { values: @sorted_map.SortedMap([]), }
  for index in 0..<dates.length() {
    result.values.set(dates[index], values[index])
  }
  result
}

///|
pub fn TimeBasket::size(self : TimeBasket) -> Int32 {
  self.values.length()
}

///|
/// Returns the value for `date`, inserting a zero entry when the date is new.
#alias("_[_]")
pub fn TimeBasket::get(self : TimeBasket, date : @time.Date) -> Double {
  self.values.get_or_init(date, () => 0.0)
}

///|
#alias("_[_]=_")
pub fn TimeBasket::set(
  self : TimeBasket,
  date : @time.Date,
  value : Double,
) -> Unit {
  self.values.set(date, value)
}

///|
pub fn TimeBasket::has_date(self : TimeBasket, date : @time.Date) -> Bool {
  self.values.contains(date)
}

///|
/// Iterates over date/value pairs in ascending date order.
pub fn TimeBasket::iter(self : TimeBasket) -> Iter[(@time.Date, Double)] {
  self.values.iter()
}

///|
/// Iterates over date/value pairs in descending date order.
pub fn TimeBasket::rev_iter(self : TimeBasket) -> Iter[(@time.Date, Double)] {
  self.values.rev_iter()
}

///|
/// Adds each entry from `other` in place, inserting missing dates.
pub fn TimeBasket::add_assign(self : TimeBasket, other : TimeBasket) -> Unit {
  for (date, value) in other.values.iter() {
    self.set(date, self.get(date) + value)
  }
}

///|
/// Subtracts each entry from `other` in place, inserting missing dates.
pub fn TimeBasket::sub_assign(self : TimeBasket, other : TimeBasket) -> Unit {
  for (date, value) in other.values.iter() {
    self.set(date, self.get(date) - value)
  }
}

///|
fn TimeBasket::copy(self : TimeBasket) -> TimeBasket {
  { values: @sorted_map.SortedMap::from_iter(self.values.iter()), }
}

///|
pub impl Add for TimeBasket with fn add(self, other) {
  let result = self.copy()
  result.add_assign(other)
  result
}

///|
pub impl Sub for TimeBasket with fn sub(self, other) {
  let result = self.copy()
  result.sub_assign(other)
  result
}

///|
pub fn TimeBasket::rebin(
  self : TimeBasket,
  buckets : ArrayView[@time.Date],
) -> TimeBasket raise @base.QlError {
  @base.ql_require(buckets.length() > 0, "empty bucket structure")
  let sorted_buckets = buckets.to_owned()
  sorted_buckets.sort()
  let result = TimeBasket::new()
  for bucket in sorted_buckets {
    result.values.set(bucket, 0.0)
  }
  for (date, value) in self.values.iter() {
    let mut upper = 0
    while upper < sorted_buckets.length() && sorted_buckets[upper] < date {
      upper += 1
    }
    let p_date = if upper == sorted_buckets.length() {
      sorted_buckets[sorted_buckets.length() - 1]
    } else {
      sorted_buckets[upper]
    }
    let n_date = if upper > 0 && upper < sorted_buckets.length() {
      Some(sorted_buckets[upper - 1])
    } else {
      None
    }
    match n_date {
      None => result.values.set(p_date, result.get(p_date) + value)
      Some(previous) =>
        if p_date == date {
          result.values.set(p_date, result.get(p_date) + value)
        } else {
          let p_days = p_date.days_since(date).to_double()
          let n_days = date.days_since(previous).to_double()
          let total_days = p_date.days_since(previous).to_double()
          result.values.set(
            p_date,
            result.get(p_date) + value * (n_days / total_days),
          )
          result.values.set(
            previous,
            result.get(previous) + value * (p_days / total_days),
          )
        }
    }
  }
  result
}
