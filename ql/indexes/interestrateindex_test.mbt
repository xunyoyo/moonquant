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

///|
suberror ForecastCallbackError {
  ForecastCallbackError(Int32)
}

///|
struct ForecastTestIndex {
  base_ : @indexes.InterestRateIndexBase
  ibor : @indexes.IborIndex
}

///|
impl @indexes.InterestRateIndex for ForecastTestIndex with fn base(self) {
  self.base_
}

///|
impl @indexes.InterestRateIndex for ForecastTestIndex with fn maturity_date(
  _,
  date,
) raise @base.QlError {
  date.add_days(3)
}

///|
impl @indexes.InterestRateIndex for ForecastTestIndex with fn forecast_fixing(
  self,
  date,
) {
  self.ibor.forecast_fixing(date)
}

///|
impl @observe.Observable for ForecastTestIndex with fn node(self) {
  self.base_.node
}

///|
impl @curvebase.Index for ForecastTestIndex with fn name(self) {
  self.base_.name_
}

///|
impl @curvebase.Index for ForecastTestIndex with fn fixing_calendar(self) {
  self.base_.fixing_calendar_
}

///|
impl @curvebase.Index for ForecastTestIndex with fn is_valid_fixing_date(
  self,
  date,
) raise @base.QlError {
  self.base_.fixing_calendar_.is_business_day(date)
}

///|
impl @curvebase.Index for ForecastTestIndex with fn fixing(
  self,
  date,
  forecast_todays_fixing?,
) raise @base.QlError {
  ignore(forecast_todays_fixing)
  @indexes.InterestRateIndex::forecast_fixing(self, date)
}

///|
test "ibor forecast and index fixing preserve wrapped forwarding errors" {
  @observe.with_saved_settings(fn() raise {
    let reference = @time.Date::new(2025, 1, 2)
    @observe.Settings::set(evaluation_date=Some(reference))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let flat = @yield.FlatForward::with_rate(reference, 0.03, day_counter)
    let flat_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    flat_handle.link_to(Some(flat))
    let composite = @yield.CompositeZeroYieldStructure::new(
      flat_handle,
      flat_handle,
      (_, _) => raise ForecastCallbackError(17),
    )
    let forwarding : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
        @observe.Observable::node(curve)
      },
    )
    forwarding.link_to(Some(composite))
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let currency : @currency.Currency = Default::default()
    let ibor = @indexes.IborIndex::new(
      "TEST",
      @time.Period::new(3, @time.Months),
      0,
      currency,
      calendar,
      @time.Unadjusted,
      false,
      day_counter,
      forwarding~,
    )
    let fixing_date = reference.add_days(1)
    let original : Error = ForecastCallbackError(17)
    let expected = original.to_string()
    let forecast = Ok(ibor.forecast_fixing(fixing_date)) catch {
      error => Err(error)
    }
    assert_true(forecast is Err(@base.Failure(message)) && message == expected)
    let index : &@curvebase.Index = ForecastTestIndex::{
      base_: ibor.ibor_base().interest_rate_index,
      ibor,
    }
    let fixing = Ok(index.fixing(fixing_date)) catch { error => Err(error) }
    assert_true(fixing is Err(@base.Failure(message)) && message == expected)
  })
}
