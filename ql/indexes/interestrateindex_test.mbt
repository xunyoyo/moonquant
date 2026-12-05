///|
struct TestInterestRateIndex {
  base_ : @indexes.InterestRateIndexBase
}

///|
impl @indexes.InterestRateIndex for TestInterestRateIndex with fn base(self) {
  self.base_
}

///|
impl @indexes.InterestRateIndex for TestInterestRateIndex with fn maturity_date(
  _,
  date,
) raise @base.QlError {
  date.add_days(3)
}

///|
impl @indexes.InterestRateIndex for TestInterestRateIndex with fn forecast_fixing(
  _,
  _,
) {
  0.05
}

///|
impl @observe.Observable for TestInterestRateIndex with fn node(self) {
  self.base_.node
}

///|
impl @curvebase.Index for TestInterestRateIndex with fn name(self) {
  self.base_.name_
}

///|
impl @curvebase.Index for TestInterestRateIndex with fn fixing_calendar(self) {
  self.base_.fixing_calendar_
}

///|
impl @curvebase.Index for TestInterestRateIndex with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  self.base_.fixing_calendar_.is_business_day(date)
}

///|
impl @curvebase.Index for TestInterestRateIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing?,
) raise @base.QlError {
  ignore(forecast_todays_fixing)
  @indexes.InterestRateIndex::forecast_fixing(self, date)
}

///|
fn test_interest_rate_index(
  tenor : @time.Period,
) -> TestInterestRateIndex raise @base.QlError {
  let calendar_impl : &@time.CalendarImpl = @time.NullCalendar::new()
  let calendar = @time.Calendar::new(implementation=Some(calendar_impl))
  let day_counter = @daycounters.Actual360::new().to_day_counter()
  let currency : @currency.Currency = Default::default()
  let base = @indexes.InterestRateIndexBase::new(
    "TEST", tenor, 0, currency, calendar, day_counter,
  )
  { base_: base, }
}

///|
test "interest rate index fixing does not anchor an unset evaluation date" {
  @observe.with_saved_settings(fn() raise {
    @observe.Settings::reset_evaluation_date()
    let index = test_interest_rate_index(@time.Period::new(3, @time.Months))
    let fixing_date = @time.Date::max_date()
    assert_eq(@indexes.InterestRateIndex::fixing(index, fixing_date), 0.05)
    assert_true(@observe.Settings::current().evaluation_date() is None)
  })
}

///|
test "interest rate index owns tenor copies" {
  let input_tenor = @time.Period::new(3, @time.Months)
  let index = test_interest_rate_index(input_tenor)
  input_tenor.mul_assign(2)
  let stored_tenor = @indexes.InterestRateIndex::tenor(index)
  assert_eq(stored_tenor.length(), 3)
  assert_true(stored_tenor.units() == @time.Months)
  assert_true(@curvebase.Index::name(index).contains("3M"))

  stored_tenor.mul_assign(2)
  let fresh_tenor = @indexes.InterestRateIndex::tenor(index)
  assert_eq(fresh_tenor.length(), 3)
  assert_true(fresh_tenor.units() == @time.Months)
}
