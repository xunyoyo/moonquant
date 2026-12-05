// Ported from QuantLib v1.44 ql/time/daycounters/actualactual.hpp.
// Ported from QuantLib v1.44 ql/time/daycounters/actualactual.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
pub(all) enum ActualActualConvention {
  ISMA
  Bond
  ISDA
  Historical
  Actual365
  AFB
  Euro
}

///|
pub struct ActualActual {
  priv counter : @time.DayCounter
}

///|
priv struct ActualActualImpl {
  convention : ActualActualConvention
  schedule : @schedules.Schedule
}

///|
pub fn ActualActual::new(
  convention : ActualActualConvention,
  schedule~ : @schedules.Schedule = @schedules.Schedule::empty_schedule(),
) -> ActualActual {
  let implementation : &@time.DayCounterImpl = ActualActualImpl::{
    convention,
    schedule,
  }
  { counter: @time.DayCounter::new(implementation=Some(implementation)), }
}

///|
pub fn ActualActual::name(self : ActualActual) -> String raise @base.QlError {
  self.counter.name()
}

///|
pub fn ActualActual::to_day_counter(self : ActualActual) -> @time.DayCounter {
  self.counter
}

///|
pub fn ActualActual::day_count(
  self : ActualActual,
  first : @time.Date,
  second : @time.Date,
) -> Int32 raise @base.QlError {
  self.counter.day_count(first, second)
}

///|
pub fn ActualActual::year_fraction(
  self : ActualActual,
  first : @time.Date,
  second : @time.Date,
  reference_period_start~ : @time.Date = Default::default(),
  reference_period_end~ : @time.Date = Default::default(),
) -> Double raise @base.QlError {
  self.counter.year_fraction(
    first,
    second,
    reference_period_start~,
    reference_period_end~,
  )
}

///|
impl @time.DayCounterImpl for ActualActualImpl with fn name(self) raise @base.QlError {
  match self.convention {
    ISMA | Bond => "Actual/Actual (ISMA)"
    ISDA | Historical | Actual365 => "Actual/Actual (ISDA)"
    AFB | Euro => "Actual/Actual (AFB)"
  }
}

///|
impl @time.DayCounterImpl for ActualActualImpl with fn day_count(
  _,
  first,
  second,
) raise @base.QlError {
  second.days_since(first)
}

///|
impl @time.DayCounterImpl for ActualActualImpl with fn year_fraction(
  self,
  first,
  second,
  reference_start,
  reference_end,
) raise @base.QlError {
  match self.convention {
    ISMA | Bond =>
      if self.schedule.empty() {
        actual_actual_old_isma_year_fraction(
          first, second, reference_start, reference_end,
        )
      } else {
        actual_actual_isma_year_fraction(self.schedule, first, second)
      }
    ISDA | Historical | Actual365 =>
      actual_actual_isda_year_fraction(first, second)
    AFB | Euro => actual_actual_afb_year_fraction(first, second)
  }
}

///|
fn actual_actual_round_months(days : Int32) -> Int32 {
  let months = 12.0 * days.to_double() / 365.0
  (months + 0.5).to_int()
}

///|
fn actual_actual_find_coupons_per_year(
  reference_start : @time.Date,
  reference_end : @time.Date,
) -> Int32 {
  let months = actual_actual_round_months(
    reference_end.days_since(reference_start),
  )
  (12.0 / months.to_double() + 0.5).to_int()
}

///|
fn actual_actual_year_fraction_with_reference_dates(
  first : @time.Date,
  second : @time.Date,
  reference_start : @time.Date,
  reference_end : @time.Date,
) -> Double raise @base.QlError {
  @base.ql_require(first <= second, "This function is only correct if d1 <= d2")
  let reference_days = reference_end.days_since(reference_start)
  let (coupon_days, coupons_per_year) = if reference_days < 16 {
    (first.add_period(@time.Period::new(1, @time.Years)).days_since(first), 1)
  } else {
    (
      reference_days,
      actual_actual_find_coupons_per_year(reference_start, reference_end),
    )
  }
  second.days_since(first).to_double() /
  (coupon_days.to_double() * coupons_per_year.to_double())
}

///|
fn actual_actual_schedule_coupon_dates(
  schedule : @schedules.Schedule,
) -> Array[@time.Date] raise @base.QlError {
  let issue_date = schedule.date(0)
  let size = schedule.size()
  let dates = schedule.dates()
  let is_first_regular = schedule.has_is_regular() && schedule.is_regular(1)
  let dates = if is_first_regular {
    dates
  } else {
    let first_coupon = schedule.date(1)
    let notional_first_coupon = schedule
      .calendar()
      .advance_period(
        first_coupon,
        schedule.tenor().multiply(-1),
        convention=schedule.business_day_convention(),
        end_of_month=schedule.end_of_month(),
      )
    let expanded = []
    if notional_first_coupon > issue_date {
      let prior = schedule
        .calendar()
        .advance_period(
          notional_first_coupon,
          schedule.tenor().multiply(-1),
          convention=schedule.business_day_convention(),
          end_of_month=schedule.end_of_month(),
        )
      expanded.push(prior)
    }
    expanded.push(notional_first_coupon)
    for index in 1..<dates.length() {
      expanded.push(dates[index])
    }
    expanded
  }
  let last_regular_index = size - 1
  let is_last_regular = schedule.has_is_regular() &&
    schedule.is_regular(last_regular_index)
  if is_last_regular {
    return dates
  }
  let notional_last_coupon = schedule
    .calendar()
    .advance_period(
      schedule.date(size - 2),
      schedule.tenor(),
      convention=schedule.business_day_convention(),
      end_of_month=schedule.end_of_month(),
    )
  let expanded = []
  for index in 0..<dates.length() {
    expanded.push(dates[index])
  }
  expanded[size - 1] = notional_last_coupon
  if notional_last_coupon < schedule.end_date() {
    let next = schedule
      .calendar()
      .advance_period(
        notional_last_coupon,
        schedule.tenor(),
        convention=schedule.business_day_convention(),
        end_of_month=schedule.end_of_month(),
      )
    expanded.push(next)
  }
  expanded
}

///|
fn actual_actual_isma_year_fraction(
  schedule : @schedules.Schedule,
  first : @time.Date,
  second : @time.Date,
) -> Double raise @base.QlError {
  if first == second {
    return 0.0
  }
  if second < first {
    return -actual_actual_isma_year_fraction(schedule, second, first)
  }
  let coupon_dates = actual_actual_schedule_coupon_dates(schedule)
  let mut first_date = coupon_dates[0]
  let mut last_date = coupon_dates[0]
  for date in coupon_dates {
    if date < first_date {
      first_date = date
    }
    if date > last_date {
      last_date = date
    }
  }
  @base.ql_require(
    first >= first_date && second <= last_date,
    "Dates out of range of schedule",
  )
  let mut sum = 0.0
  for index in 0..<(coupon_dates.length() - 1) {
    let start = coupon_dates[index]
    let end = coupon_dates[index + 1]
    if first < end && second > start {
      let clipped_start = if first > start { first } else { start }
      let clipped_end = if second < end { second } else { end }
      sum += actual_actual_year_fraction_with_reference_dates(
        clipped_start, clipped_end, start, end,
      )
    }
  }
  sum
}

///|
fn actual_actual_old_isma_year_fraction(
  first : @time.Date,
  second : @time.Date,
  reference_start : @time.Date,
  reference_end : @time.Date,
) -> Double raise @base.QlError {
  if first == second {
    return 0.0
  }
  if first > second {
    return -actual_actual_old_isma_year_fraction(
      second, first, reference_start, reference_end,
    )
  }
  let absent : @time.Date = Default::default()
  let mut ref_start = if reference_start != absent {
    reference_start
  } else {
    first
  }
  let mut ref_end = if reference_end != absent { reference_end } else { second }
  @base.ql_require(
    ref_end > ref_start && ref_end > first,
    "invalid reference period",
  )
  let mut months = actual_actual_round_months(ref_end.days_since(ref_start))
  if months == 0 {
    ref_start = first
    ref_end = first.add_period(@time.Period::new(1, @time.Years))
    months = 12
  }
  let period = months.to_double() / 12.0
  if second <= ref_end {
    if first >= ref_start {
      period *
      second.days_since(first).to_double() /
      ref_end.days_since(ref_start).to_double()
    } else {
      let previous = ref_start.sub_period(
        @time.Period::new(months, @time.Months),
      )
      if second > ref_start {
        actual_actual_old_isma_year_fraction(
          first, ref_start, previous, ref_start,
        ) +
        actual_actual_old_isma_year_fraction(
          ref_start, second, ref_start, ref_end,
        )
      } else {
        actual_actual_old_isma_year_fraction(first, second, previous, ref_start)
      }
    }
  } else {
    @base.ql_require(
      first >= ref_start,
      "invalid dates: d1 < refPeriodStart < refPeriodEnd < d2",
    )
    let mut sum = actual_actual_old_isma_year_fraction(
      first, ref_end, ref_start, ref_end,
    )
    let mut index = 0
    let mut new_ref_start = ref_end
    let mut new_ref_end = ref_end.add_period(
      @time.Period::new(months, @time.Months),
    )
    while second >= new_ref_end {
      sum += period
      index += 1
      new_ref_start = ref_end.add_period(
        @time.Period::new(months * index, @time.Months),
      )
      new_ref_end = ref_end.add_period(
        @time.Period::new(months * (index + 1), @time.Months),
      )
    }
    sum +
    actual_actual_old_isma_year_fraction(
      new_ref_start, second, new_ref_start, new_ref_end,
    )
  }
}

///|
fn actual_actual_isda_year_fraction(
  first : @time.Date,
  second : @time.Date,
) -> Double raise @base.QlError {
  if first == second {
    return 0.0
  }
  if first > second {
    return -actual_actual_isda_year_fraction(second, first)
  }
  let year1 = first.year()
  let year2 = second.year()
  let days_in_year1 = if @time.Date::is_leap(year1) { 366.0 } else { 365.0 }
  let days_in_year2 = if @time.Date::is_leap(year2) { 366.0 } else { 365.0 }
  let start_of_next_year = @time.Date::new(year1 + 1, 1, 1)
  let start_of_second_year = @time.Date::new(year2, 1, 1)
  (year2 - year1 - 1).to_double() +
  start_of_next_year.days_since(first).to_double() / days_in_year1 +
  second.days_since(start_of_second_year).to_double() / days_in_year2
}

///|
fn actual_actual_afb_year_fraction(
  first : @time.Date,
  second : @time.Date,
) -> Double raise @base.QlError {
  if first == second {
    return 0.0
  }
  if first > second {
    return -actual_actual_afb_year_fraction(second, first)
  }
  let mut new_second = second
  let mut temp = second
  let mut sum = 0.0
  while temp > first {
    temp = new_second.sub_period(@time.Period::new(1, @time.Years))
    if temp.day() == 28 && temp.month() == 2 && @time.Date::is_leap(temp.year()) {
      temp = temp.add_days(1)
    }
    if temp >= first {
      sum += 1.0
      new_second = temp
    }
  }
  let mut denominator = 365.0
  if @time.Date::is_leap(new_second.year()) {
    temp = @time.Date::new(new_second.year(), 2, 29)
    if new_second > temp && first <= temp {
      denominator += 1.0
    }
  } else if @time.Date::is_leap(first.year()) {
    temp = @time.Date::new(first.year(), 2, 29)
    if new_second > temp && first <= temp {
      denominator += 1.0
    }
  }
  sum + new_second.days_since(first).to_double() / denominator
}
