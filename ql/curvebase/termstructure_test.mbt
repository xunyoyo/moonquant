///|
struct CurveTestDayCounter(Unit)

///|
impl @time.DayCounterImpl for CurveTestDayCounter with fn name(_) raise @base.QlError {
  "Actual/365 Fixed"
}

///|
impl @time.DayCounterImpl for CurveTestDayCounter with fn day_count(
  _,
  first,
  last,
) {
  last.days_since(first)
}

///|
impl @time.DayCounterImpl for CurveTestDayCounter with fn year_fraction(
  _,
  first,
  last,
  _,
  _,
) {
  last.days_since(first).to_double() / 365.0
}

///|
struct CurveTestStructure {
  base : @curvebase.TermStructureBase
  reference_date_ : @time.Date?
  counter : @time.DayCounter
  max_date_ : @time.Date
  settlement_days_ : Int32
  mut max_date_calls : Int32
}

///|
impl @observe.Observable for CurveTestStructure with fn node(self) {
  self.base.node
}

///|
impl @curvebase.TermStructure for CurveTestStructure with fn base(self) {
  self.base
}

///|
impl @curvebase.TermStructure for CurveTestStructure with fn max_date(self) {
  self.max_date_calls += 1
  self.max_date_
}

///|
impl @curvebase.TermStructure for CurveTestStructure with fn day_counter(self) {
  self.counter
}

///|
impl @curvebase.TermStructure for CurveTestStructure with fn calendar(self) {
  self.base.calendar()
}

///|
impl @curvebase.TermStructure for CurveTestStructure with fn settlement_days(
  self,
) raise @base.QlError {
  self.settlement_days_
}

///|
impl @curvebase.TermStructure for CurveTestStructure with fn reference_date(
  self,
) raise @base.QlError {
  match self.reference_date_ {
    Some(date) => date
    None => self.base.reference_date(self)
  }
}

///|
fn test_curve(
  base : @curvebase.TermStructureBase,
  reference_date? : @time.Date,
  counter? : @time.DayCounter,
  max_date~ : @time.Date,
  settlement_days~ : Int32 = 2,
) -> CurveTestStructure {
  {
    base,
    reference_date_: reference_date,
    counter: counter.unwrap_or(@time.DayCounter::new()),
    max_date_: max_date,
    settlement_days_: settlement_days,
    max_date_calls: 0,
  }
}

///|
test "moving reference date refreshes after an evaluation date change" {
  @observe.with_saved_settings(fn() raise {
    let evaluation_date = @time.Date::new(2024, 6, 15)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
    let base = @curvebase.TermStructureBase::with_settlement_days(
      2,
      @time.Calendar::new(implementation=Some(null_calendar)),
    )
    let curve = test_curve(base, max_date=@time.Date::new(2024, 12, 31))
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      @time.Date::new(2024, 6, 17),
    )
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 6, 16)))
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      @time.Date::new(2024, 6, 18),
    )
  })
}

///|
test "moving reference date uses overridden calendar and settlement days" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::set(evaluation_date=Some(@time.Date::new(2024, 6, 17)))
    let null_calendar : &@time.CalendarImpl = @time.NullCalendar::new()
    let base = @curvebase.TermStructureBase::with_settlement_days(
      2,
      @time.Calendar::new(implementation=Some(null_calendar)),
    )
    let curve = test_curve(
      base,
      max_date=@time.Date::new(2024, 12, 31),
      settlement_days=1,
    )
    assert_eq(
      @curvebase.TermStructure::reference_date(curve),
      @time.Date::new(2024, 6, 18),
    )
  })
}

///|
test "time conversion and max time use overridden reference date and day counter" {
  let base = @curvebase.TermStructureBase::new()
  let counter : &@time.DayCounterImpl = CurveTestDayCounter(())
  let day_counter = @time.DayCounter::new(implementation=Some(counter))
  let reference_date = @time.Date::new(2024, 1, 1)
  let curve = test_curve(
    base,
    reference_date~,
    counter=day_counter,
    max_date=@time.Date::new(2024, 12, 31),
  )
  assert_eq(
    @curvebase.TermStructure::time_from_reference(
      curve,
      @curvebase.TermStructure::max_date(curve),
    ),
    1.0,
  )
  assert_eq(@curvebase.TermStructure::max_time(curve), 1.0)
}

///|
test "range checks skip upper bounds when extrapolation is explicitly allowed" {
  let base = @curvebase.TermStructureBase::with_reference_date(
    @time.Date::new(2024, 1, 1),
  )
  let curve = test_curve(
    base,
    reference_date=@time.Date::new(2024, 1, 1),
    max_date=@time.Date::new(2024, 12, 31),
  )
  base.check_range_time(curve, 0.25, true)
  base.check_range_date(curve, @time.Date::new(2024, 2, 1), true)
  assert_eq(curve.max_date_calls, 0)
}

///|
test "term structure extrapolation methods keep their default arguments" {
  let base = @curvebase.TermStructureBase::new()
  let curve = test_curve(base, max_date=@time.Date::new(2024, 12, 31))
  @curvebase.TermStructure::enable_extrapolation(curve)
  assert_true(@curvebase.TermStructure::allows_extrapolation(curve))
  @curvebase.TermStructure::disable_extrapolation(curve)
  assert_false(@curvebase.TermStructure::allows_extrapolation(curve))
}
