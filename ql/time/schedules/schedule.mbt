// Ported from QuantLib v1.44 ql/time/schedule.hpp.
// Ported from QuantLib v1.44 ql/time/schedule.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007, 2011 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2003, 2004, 2005, 2006, 2009 StatPro Italia srl
// Copyright (C) 2006, 2007, 2008, 2010, 2011, 2015 Ferdinando Ametrano
// Copyright (C) 2009, 2012 StatPro Italia srl

///|
/// Payment dates and optional information about their generation.
struct Schedule {
  tenor : @time.Period?
  calendar : @time.Calendar
  convention : @time.BusinessDayConvention
  termination_date_convention : @time.BusinessDayConvention?
  rule : @time.DateGeneration?
  end_of_month : Bool?
  first_date : @time.Date
  next_to_last_date : @time.Date
  dates : Array[@time.Date]
  regular : Array[Bool]
}

///|
fn null_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @time.NullCalendar::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
/// Construct the empty schedule. Its calendar has no implementation.
pub fn Schedule::empty_schedule() -> Schedule {
  {
    tenor: None,
    calendar: @time.Calendar::new(),
    convention: Following,
    termination_date_convention: None,
    rule: None,
    end_of_month: None,
    first_date: Default::default(),
    next_to_last_date: Default::default(),
    dates: [],
    regular: [],
  }
}

///|
pub impl Default for Schedule with fn default() {
  Schedule::empty_schedule()
}

///|
/// Construct from supplied dates without adjusting or sorting them.
pub fn Schedule::from_dates(
  dates : ArrayView[@time.Date],
  calendar~ : @time.Calendar = null_calendar(),
  convention~ : @time.BusinessDayConvention = Unadjusted,
  termination_date_convention? : @time.BusinessDayConvention,
  tenor? : @time.Period,
  rule? : @time.DateGeneration,
  end_of_month? : Bool,
  is_regular~ : ArrayView[Bool] = [],
) -> Schedule raise @base.QlError {
  let end_of_month = match tenor {
    Some(period) if !allows_end_of_month(period) => Some(false)
    _ => end_of_month
  }
  @base.ql_require(
    is_regular.is_empty() || is_regular.length() == dates.length() - 1,
    "isRegular size must be zero or equal to the number of dates minus 1",
  )
  {
    tenor: tenor.map(period => period.copy()),
    calendar,
    convention,
    termination_date_convention,
    rule,
    end_of_month,
    first_date: Default::default(),
    next_to_last_date: Default::default(),
    dates: dates.to_owned(),
    regular: is_regular.to_owned(),
  }
}

///|
pub fn allows_end_of_month(tenor : @time.Period) -> Bool {
  (tenor.units() == Months || tenor.units() == Years) && tenor.length() > 0
}

///|
fn uses_twentieth(rule : @time.DateGeneration) -> Bool {
  match rule {
    Twentieth | TwentiethIMM | OldCDS | CDS | CDS2015 => true
    _ => false
  }
}

///|
fn uses_quarterly_twentieth(rule : @time.DateGeneration) -> Bool {
  match rule {
    TwentiethIMM | OldCDS | CDS | CDS2015 => true
    _ => false
  }
}

///|
fn next_twentieth(
  date : @time.Date,
  rule : @time.DateGeneration,
) -> @time.Date raise @base.QlError {
  let twentieth = @time.Date::new(date.year(), date.month(), 20)
  let result = if twentieth < date {
    twentieth.add_period(@time.Period::new(1, Months))
  } else {
    twentieth
  }
  let remainder = result.month() % 3
  if uses_quarterly_twentieth(rule) && remainder != 0 {
    result.add_period(@time.Period::new(3 - remainder, Months))
  } else {
    result
  }
}

///|
pub fn previous_twentieth(
  date : @time.Date,
  rule : @time.DateGeneration,
) -> @time.Date raise @base.QlError {
  let twentieth = @time.Date::new(date.year(), date.month(), 20)
  let result = if twentieth > date {
    twentieth.sub_period(@time.Period::new(1, Months))
  } else {
    twentieth
  }
  let remainder = result.month() % 3
  if uses_quarterly_twentieth(rule) && remainder != 0 {
    result.sub_period(@time.Period::new(remainder, Months))
  } else {
    result
  }
}

///|
fn resolve_reference_date(date : @time.Date) -> @time.Date raise @base.QlError {
  if date != Default::default() {
    return date
  }
  match @observe.Settings::current().evaluation_date() {
    Some(evaluation_date) => evaluation_date
    None => @time.Date::todays_date()
  }
}

///|
pub fn Schedule::new(
  effective_date : @time.Date,
  termination_date : @time.Date,
  tenor : @time.Period,
  calendar : @time.Calendar,
  convention : @time.BusinessDayConvention,
  termination_date_convention : @time.BusinessDayConvention,
  rule : @time.DateGeneration,
  end_of_month : Bool,
  first_date~ : @time.Date = Default::default(),
  next_to_last_date~ : @time.Date = Default::default(),
) -> Schedule raise @base.QlError {
  let absent : @time.Date = Default::default()
  let first = if first_date == effective_date { absent } else { first_date }
  let next_to_last = if next_to_last_date == termination_date {
    absent
  } else {
    next_to_last_date
  }
  let end_of_month = allows_end_of_month(tenor) && end_of_month

  @base.ql_require(termination_date != absent, "null termination date")
  let effective = if effective_date == absent &&
    first_date == absent &&
    rule == Backward {
    let evaluation = resolve_reference_date(absent)
    @base.ql_require(evaluation < termination_date, "null effective date")
    let anchor = if next_to_last_date != absent {
      next_to_last_date
    } else {
      termination_date
    }
    let years = anchor.days_since(evaluation) / 366 + 1
    anchor.sub_period(@time.Period::new(years, Years))
  } else {
    @base.ql_require(effective_date != absent, "null effective date")
    effective_date
  }
  @base.ql_require(
    effective < termination_date,
    "effective date (\{effective}) later than or equal to termination date (\{termination_date})",
  )
  if tenor.length() < 0 {
    @base.ql_require(
      false,
      "non positive tenor (\{tenor.format_short()}) not allowed",
    )
  }
  let rule = if tenor.length() == 0 { @time.Zero } else { rule }
  validate_stub_dates(first, next_to_last, effective, termination_date, rule)

  let dates : Array[@time.Date] = []
  let regular : Array[Bool] = []
  let mut seed = absent
  let mut exit_date = absent
  let mut stored_tenor = tenor.copy()
  let stepping_calendar = null_calendar()
  fn advance(
    date : @time.Date,
    periods : Int32,
  ) -> @time.Date raise @base.QlError {
    stepping_calendar.advance_period(
      date,
      tenor.multiply(periods),
      convention~,
      end_of_month~,
    )
  }
  fn distinct(
    left : @time.Date,
    right : @time.Date,
    convention : @time.BusinessDayConvention,
  ) -> Bool raise @base.QlError {
    calendar.adjust(left, convention~) != calendar.adjust(right, convention~)
  }

  let is_cds = rule == CDS || rule == CDS2015
  match rule {
    Zero => {
      stored_tenor = @time.Period::new(0, Years)
      dates.push(effective)
      dates.push(termination_date)
      regular.push(true)
    }
    Backward => {
      dates.push(termination_date)
      seed = termination_date
      if next_to_last != absent {
        dates.push(next_to_last)
        regular.push(advance(seed, -1) == next_to_last)
        seed = next_to_last
      }
      exit_date = if first != absent { first } else { effective }
      for periods = 1; ; periods = periods + 1 {
        let date = advance(seed, -periods)
        let last = dates[dates.length() - 1]
        if date < exit_date {
          if first != absent && distinct(last, first, convention) {
            dates.push(first)
            regular.push(advance(last, -1) == first)
          }
          break
        }
        if distinct(last, date, convention) {
          dates.push(date)
          regular.push(true)
        }
      }
      let last = dates[dates.length() - 1]
      if distinct(last, effective, convention) {
        dates.push(effective)
        regular.push(advance(last, -1) == effective)
      }
      dates.rev_in_place()
      regular.rev_in_place()
    }
    _ => {
      @base.ql_require(
        rule == Forward || !end_of_month,
        "endOfMonth convention incompatible with \{rule} date generation rule",
      )
      if is_cds {
        let previous = previous_twentieth(effective, rule)
        if calendar.adjust(previous, convention~) > effective {
          dates.push(previous.sub_period(@time.Period::new(3, Months)))
          regular.push(true)
        }
        dates.push(previous)
      } else {
        dates.push(effective)
      }
      seed = dates[dates.length() - 1]
      if first != absent {
        dates.push(first)
        regular.push(advance(seed, 1) == first)
        seed = first
      } else if uses_twentieth(rule) {
        let mut next = next_twentieth(effective, rule)
        if rule == OldCDS && next.days_since(effective) < 30 {
          next = next_twentieth(next.add_days(1), rule)
        }
        if next != effective {
          dates.push(next)
          regular.push(is_cds)
          seed = next
        }
      }
      exit_date = if next_to_last != absent {
        next_to_last
      } else {
        termination_date
      }
      for periods = 1; ; periods = periods + 1 {
        let date = advance(seed, periods)
        let last = dates[dates.length() - 1]
        if date > exit_date {
          if next_to_last != absent && distinct(last, next_to_last, convention) {
            dates.push(next_to_last)
            regular.push(advance(last, 1) == next_to_last)
          }
          break
        }
        if distinct(last, date, convention) {
          dates.push(date)
          regular.push(true)
        }
      }
      if distinct(
          dates[dates.length() - 1],
          termination_date,
          termination_date_convention,
        ) {
        if uses_twentieth(rule) {
          dates.push(next_twentieth(termination_date, rule))
          regular.push(true)
        } else {
          dates.push(termination_date)
          regular.push(false)
        }
      }
    }
  }

  if rule == ThirdWednesday || rule == ThirdWednesdayInclusive {
    let start = if rule == ThirdWednesdayInclusive { 0 } else { 1 }
    let stop = if rule == ThirdWednesdayInclusive {
      dates.length()
    } else {
      dates.length() - 1
    }
    for i in start..<stop {
      let date = dates[i]
      dates[i] = @time.Date::nth_weekday(
        3,
        Wednesday,
        date.calendar_month(),
        date.year(),
      )
    }
  }

  if convention != Unadjusted && rule != OldCDS {
    dates[0] = calendar.adjust(dates[0], convention~)
  }
  let last = dates.length() - 1
  if termination_date_convention != Unadjusted && !is_cds {
    dates[last] = calendar.adjust(
      dates[last],
      convention=termination_date_convention,
    )
  }

  let adjust_to_eom = end_of_month && calendar.is_end_of_month(seed)
  for i in 1..<last {
    let date = if adjust_to_eom { dates[i].end_of_month() } else { dates[i] }
    dates[i] = calendar.adjust(date, convention~)
  }

  if last >= 1 && dates[last - 1] >= dates[last] {
    if regular.length() >= 2 {
      regular[last - 2] = dates[last - 1] == dates[last]
    }
    dates[last - 1] = dates[last]
    ignore(dates.pop())
    ignore(regular.pop())
  }
  if dates.length() >= 2 && dates[1] <= dates[0] {
    if regular.length() >= 2 {
      regular[1] = dates[1] == dates[0]
    }
    dates[1] = dates[0]
    ignore(dates.remove(0))
    ignore(regular.remove(0))
  }
  if dates.length() <= 1 {
    @base.ql_ensure(
      false,
      "degenerate single date (\{dates[0]}) schedule\n seed date: \{seed}\n exit date: \{exit_date}\n effective date: \{effective}\n first date: \{first_date}\n next to last date: \{next_to_last_date}\n termination date: \{termination_date}\n generation rule: \{rule}\n end of month: \{end_of_month}",
    )
  }
  {
    tenor: Some(stored_tenor),
    calendar,
    convention,
    termination_date_convention: Some(termination_date_convention),
    rule: Some(rule),
    end_of_month: Some(end_of_month),
    first_date: first,
    next_to_last_date: next_to_last,
    dates,
    regular,
  }
}

///|
fn validate_stub_dates(
  first : @time.Date,
  next_to_last : @time.Date,
  effective : @time.Date,
  termination : @time.Date,
  rule : @time.DateGeneration,
) -> Unit raise @base.QlError {
  let absent : @time.Date = Default::default()
  if first != absent {
    match rule {
      Backward | Forward =>
        @base.ql_require(
          first > effective && first <= termination,
          "first date (\{first}) out of effective-termination date range (\{effective}, \{termination}]",
        )
      ThirdWednesday =>
        @base.ql_require(
          @futures_codes.IMM::is_imm_date(first, main_cycle=false),
          "first date (\{first}) is not an IMM date",
        )
      ThirdWednesdayInclusive => @base.ql_fail("unknown rule (\{rule})")
      _ =>
        @base.ql_fail(
          "first date incompatible with \{rule} date generation rule",
        )
    }
  }
  if next_to_last != absent {
    match rule {
      Backward | Forward =>
        @base.ql_require(
          next_to_last >= effective && next_to_last < termination,
          "next to last date (\{next_to_last}) out of effective-termination date range [\{effective}, \{termination})",
        )
      ThirdWednesday =>
        @base.ql_require(
          @futures_codes.IMM::is_imm_date(next_to_last, main_cycle=false),
          "next-to-last date (\{next_to_last}) is not an IMM date",
        )
      ThirdWednesdayInclusive => @base.ql_fail("unknown rule (\{rule})")
      _ =>
        @base.ql_fail(
          "next to last date incompatible with \{rule} date generation rule",
        )
    }
  }
}

///|
pub fn Schedule::size(self : Schedule) -> Int32 {
  self.dates.length()
}

///|
pub fn Schedule::empty(self : Schedule) -> Bool {
  self.dates.is_empty()
}

///|
#alias("_[_]")
pub fn Schedule::unsafe_get(self : Schedule, index : Int32) -> @time.Date {
  self.dates[index]
}

///|
pub fn Schedule::at(
  self : Schedule,
  index : Int32,
) -> @time.Date raise @base.QlError {
  @base.ql_require(
    index >= 0 && index < self.size(),
    "date index (\{index}) outside schedule of size \{self.size()}",
  )
  self[index]
}

///|
pub fn Schedule::date(
  self : Schedule,
  index : Int32,
) -> @time.Date raise @base.QlError {
  self.at(index)
}

///|
/// Returns a copy of the dates (K0033).
pub fn Schedule::dates(self : Schedule) -> Array[@time.Date] {
  self.dates.copy()
}

///|
pub fn Schedule::front(self : Schedule) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.empty(), "no front date for empty schedule")
  self[0]
}

///|
pub fn Schedule::back(self : Schedule) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.empty(), "no back date for empty schedule")
  self[self.size() - 1]
}

///|
pub fn Schedule::start_date(self : Schedule) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.empty(), "empty Schedule: no start date")
  self[0]
}

///|
pub fn Schedule::end_date(self : Schedule) -> @time.Date raise @base.QlError {
  @base.ql_require(!self.empty(), "empty Schedule: no end date")
  self[self.size() - 1]
}

///|
pub fn Schedule::calendar(self : Schedule) -> @time.Calendar {
  self.calendar
}

///|
pub fn Schedule::business_day_convention(
  self : Schedule,
) -> @time.BusinessDayConvention {
  self.convention
}

///|
pub fn Schedule::has_tenor(self : Schedule) -> Bool {
  self.tenor is Some(_)
}

///|
/// Returns a copy of the tenor (K0033).
pub fn Schedule::tenor(self : Schedule) -> @time.Period raise @base.QlError {
  @base.ql_require(self.has_tenor(), "full interface (tenor) not available")
  self.tenor.unwrap().copy()
}

///|
pub fn Schedule::has_termination_date_business_day_convention(
  self : Schedule,
) -> Bool {
  self.termination_date_convention is Some(_)
}

///|
pub fn Schedule::termination_date_business_day_convention(
  self : Schedule,
) -> @time.BusinessDayConvention raise @base.QlError {
  @base.ql_require(
    self.has_termination_date_business_day_convention(),
    "full interface (termination date bdc) not available",
  )
  self.termination_date_convention.unwrap()
}

///|
pub fn Schedule::has_rule(self : Schedule) -> Bool {
  self.rule is Some(_)
}

///|
pub fn Schedule::rule(
  self : Schedule,
) -> @time.DateGeneration raise @base.QlError {
  @base.ql_require(self.has_rule(), "full interface (rule) not available")
  self.rule.unwrap()
}

///|
pub fn Schedule::has_end_of_month(self : Schedule) -> Bool {
  self.end_of_month is Some(_)
}

///|
pub fn Schedule::end_of_month(self : Schedule) -> Bool raise @base.QlError {
  @base.ql_require(
    self.has_end_of_month(),
    "full interface (end of month) not available",
  )
  self.end_of_month.unwrap()
}

///|
pub fn Schedule::has_is_regular(self : Schedule) -> Bool {
  !self.regular.is_empty()
}

///|
/// The period index is one-based, as in QuantLib.
pub fn Schedule::is_regular(
  self : Schedule,
  index : Int32,
) -> Bool raise @base.QlError {
  @base.ql_require(
    self.has_is_regular(),
    "full interface (isRegular) not available",
  )
  @base.ql_require(
    index > 0 && index <= self.regular.length(),
    "index (\{index}) must be in [1, \{self.regular.length()}]",
  )
  self.regular[index - 1]
}

///|
/// Returns a copy of the regularity flags (K0033).
pub fn Schedule::regularity(self : Schedule) -> Array[Bool] raise @base.QlError {
  @base.ql_require(
    self.has_is_regular(),
    "full interface (isRegular) not available",
  )
  self.regular.copy()
}

///|
/// Iterates over the dates in schedule order (C++ begin/end, D0060).
pub fn Schedule::iter(self : Schedule) -> Iter[@time.Date] {
  self.dates.iter()
}

///|
/// Returns the index of the first date on or after the reference date.
/// The index equals `size()` when the search reaches the end.
pub fn Schedule::lower_bound(
  self : Schedule,
  ref_date~ : @time.Date = Default::default(),
) -> Int32 raise @base.QlError {
  let date = resolve_reference_date(ref_date)
  for first = 0, count = self.size(); count > 0; {
    let step = count / 2
    let middle = first + step
    if self[middle] < date {
      continue middle + 1, count - step - 1
    }
    continue first, step
  } nobreak {
    first
  }
}

///|
pub fn Schedule::next_date(
  self : Schedule,
  ref_date : @time.Date,
) -> @time.Date raise @base.QlError {
  let index = self.lower_bound(ref_date~)
  self.dates.get(index).unwrap_or(Default::default())
}

///|
pub fn Schedule::previous_date(
  self : Schedule,
  ref_date : @time.Date,
) -> @time.Date raise @base.QlError {
  let index = self.lower_bound(ref_date~)
  self.dates.get(index - 1).unwrap_or(Default::default())
}

///|
pub fn Schedule::after(
  self : Schedule,
  truncation_date : @time.Date,
) -> Schedule raise @base.QlError {
  let last = self.back()
  @base.ql_require(
    truncation_date < last,
    "truncation date \{truncation_date} must be before the last schedule date \{last}",
  )
  if truncation_date <= self[0] {
    return self
  }

  let first = for index = 0; ; index = index + 1 {
    if self[index] >= truncation_date {
      break index
    }
  }
  let dates = self.dates[first:].to_owned()
  let flags_start = first.min(self.regular.length())
  let regular = self.regular[flags_start:].to_owned()
  let convention = if truncation_date != dates[0] {
    dates.insert(0, truncation_date)
    regular.insert(0, false)
    @time.Unadjusted
  } else {
    self.convention
  }
  let absent : @time.Date = Default::default()
  {
    ..self,
    dates,
    regular,
    termination_date_convention: Some(convention),
    first_date: if self.first_date <= truncation_date {
      absent
    } else {
      self.first_date
    },
    next_to_last_date: if self.next_to_last_date <= truncation_date {
      absent
    } else {
      self.next_to_last_date
    },
  }
}

///|
pub fn Schedule::until(
  self : Schedule,
  truncation_date : @time.Date,
) -> Schedule raise @base.QlError {
  let first = self.front()
  @base.ql_require(
    truncation_date > first,
    "truncation date \{truncation_date} must be later than schedule first date \{first}",
  )
  if truncation_date >= self[self.size() - 1] {
    return self
  }

  let last = for index = self.size() - 1; ; index = index - 1 {
    if self[index] <= truncation_date {
      break index
    }
  }
  let dates = self.dates[:last + 1].to_owned()
  let flags_end = (self.regular.length() - (self.size() - 1 - last)).max(0)
  let regular = self.regular[:flags_end].to_owned()
  let convention = if truncation_date != dates[last] {
    dates.push(truncation_date)
    regular.push(false)
    @time.Unadjusted
  } else {
    self.convention
  }
  let absent : @time.Date = Default::default()
  {
    ..self,
    dates,
    regular,
    termination_date_convention: Some(convention),
    first_date: if self.first_date >= truncation_date {
      absent
    } else {
      self.first_date
    },
    next_to_last_date: if self.next_to_last_date >= truncation_date {
      absent
    } else {
      self.next_to_last_date
    },
  }
}

///|
/// Builder for a rule-based schedule.
struct MakeSchedule {
  mut calendar : @time.Calendar
  mut effective_date : @time.Date
  mut termination_date : @time.Date
  mut tenor : @time.Period?
  mut convention : @time.BusinessDayConvention?
  mut termination_date_convention : @time.BusinessDayConvention?
  mut rule : @time.DateGeneration
  mut end_of_month : Bool
  mut first_date : @time.Date
  mut next_to_last_date : @time.Date
}

///|
pub fn MakeSchedule::new() -> MakeSchedule {
  {
    calendar: @time.Calendar::new(),
    effective_date: Default::default(),
    termination_date: Default::default(),
    tenor: None,
    convention: None,
    termination_date_convention: None,
    rule: Backward,
    end_of_month: false,
    first_date: Default::default(),
    next_to_last_date: Default::default(),
  }
}

///|
pub fn MakeSchedule::from(
  self : MakeSchedule,
  effective_date : @time.Date,
) -> MakeSchedule {
  self.effective_date = effective_date
  self
}

///|
pub fn MakeSchedule::to(
  self : MakeSchedule,
  termination_date : @time.Date,
) -> MakeSchedule {
  self.termination_date = termination_date
  self
}

///|
pub fn MakeSchedule::with_tenor(
  self : MakeSchedule,
  tenor : @time.Period,
) -> MakeSchedule {
  self.tenor = Some(tenor.copy())
  self
}

///|
pub fn MakeSchedule::with_frequency(
  self : MakeSchedule,
  frequency : @time.Frequency,
) -> MakeSchedule raise @base.QlError {
  self.tenor = Some(@time.Period::from_frequency(frequency))
  self
}

///|
pub fn MakeSchedule::with_calendar(
  self : MakeSchedule,
  calendar : @time.Calendar,
) -> MakeSchedule {
  self.calendar = calendar
  self
}

///|
pub fn MakeSchedule::with_convention(
  self : MakeSchedule,
  convention : @time.BusinessDayConvention,
) -> MakeSchedule {
  self.convention = Some(convention)
  self
}

///|
pub fn MakeSchedule::with_termination_date_convention(
  self : MakeSchedule,
  convention : @time.BusinessDayConvention,
) -> MakeSchedule {
  self.termination_date_convention = Some(convention)
  self
}

///|
pub fn MakeSchedule::with_rule(
  self : MakeSchedule,
  rule : @time.DateGeneration,
) -> MakeSchedule {
  self.rule = rule
  self
}

///|
pub fn MakeSchedule::forwards(self : MakeSchedule) -> MakeSchedule {
  self.with_rule(Forward)
}

///|
pub fn MakeSchedule::backwards(self : MakeSchedule) -> MakeSchedule {
  self.with_rule(Backward)
}

///|
pub fn MakeSchedule::end_of_month(
  self : MakeSchedule,
  flag~ : Bool = true,
) -> MakeSchedule {
  self.end_of_month = flag
  self
}

///|
pub fn MakeSchedule::with_first_date(
  self : MakeSchedule,
  date : @time.Date,
) -> MakeSchedule {
  self.first_date = date
  self
}

///|
pub fn MakeSchedule::with_next_to_last_date(
  self : MakeSchedule,
  date : @time.Date,
) -> MakeSchedule {
  self.next_to_last_date = date
  self
}

///|
/// Converts the builder to a schedule.
pub fn MakeSchedule::build(self : MakeSchedule) -> Schedule raise @base.QlError {
  let absent : @time.Date = Default::default()
  @base.ql_require(self.effective_date != absent, "effective date not provided")
  @base.ql_require(
    self.termination_date != absent,
    "termination date not provided",
  )
  @base.ql_require(self.tenor is Some(_), "tenor/frequency not provided")
  let no_calendar = self.calendar.empty()
  let convention = self.convention.unwrap_or(
    if no_calendar {
      Unadjusted
    } else {
      Following
    },
  )
  let calendar = if no_calendar { null_calendar() } else { self.calendar }
  Schedule::new(
    self.effective_date,
    self.termination_date,
    self.tenor.unwrap(),
    calendar,
    convention,
    self.termination_date_convention.unwrap_or(convention),
    self.rule,
    self.end_of_month,
    first_date=self.first_date,
    next_to_last_date=self.next_to_last_date,
  )
}
