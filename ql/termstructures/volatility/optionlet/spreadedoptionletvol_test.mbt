///|
struct SpreadedOptionletTestUnderlying {
  base_ : @optionlet.OptionletVolatilityStructureBase
  max_date_ : @time.Date
  min_strike_ : Double
  max_strike_ : Double
  volatility_type_ : @volatility.VolatilityType
  displacement_ : Double
}

///|
fn spreaded_optionlet_test_underlying(
  max_date : @time.Date,
  calendar : @time.Calendar,
  business_day_convention : @time.BusinessDayConvention,
  day_counter : @time.DayCounter,
  min_strike : Double,
  max_strike : Double,
  volatility_type : @volatility.VolatilityType,
  displacement : Double,
) -> SpreadedOptionletTestUnderlying raise @base.QlError {
  {
    base_: @optionlet.OptionletVolatilityStructureBase::with_reference_date(
      @time.Date::new(2025, 1, 2),
      calendar,
      business_day_convention,
      day_counter~,
    ),
    max_date_: max_date,
    min_strike_: min_strike,
    max_strike_: max_strike,
    volatility_type_: volatility_type,
    displacement_: displacement,
  }
}

///|
pub impl @observe.Observable for SpreadedOptionletTestUnderlying with fn node(
  self,
) {
  self.base_.volatility_base().term_structure().node
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletTestUnderlying with fn base(
  self,
) {
  self.base_.volatility_base().term_structure()
}

///|
pub impl @curvebase.TermStructure for SpreadedOptionletTestUnderlying with fn max_date(
  self,
) {
  self.max_date_
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletTestUnderlying with fn volatility_base(
  self,
) {
  self.base_.volatility_base()
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletTestUnderlying with fn min_strike(
  self,
) {
  self.min_strike_
}

///|
pub impl @volatility.VolatilityTermStructure for SpreadedOptionletTestUnderlying with fn max_strike(
  self,
) {
  self.max_strike_
}

///|
pub impl @optionlet.OptionletVolatilityStructure for SpreadedOptionletTestUnderlying with fn optionlet_base(
  self,
) {
  self.base_
}

///|
pub impl @optionlet.OptionletVolatilityStructure for SpreadedOptionletTestUnderlying with fn volatility_type(
  self,
) {
  self.volatility_type_
}

///|
pub impl @optionlet.OptionletVolatilityStructure for SpreadedOptionletTestUnderlying with fn displacement(
  self,
) {
  self.displacement_
}

///|
pub impl @optionlet.OptionletVolatilityStructure for SpreadedOptionletTestUnderlying with fn volatility_impl_time(
  _,
  _,
  _,
) {
  0.20
}

///|
pub impl @optionlet.OptionletVolatilityStructure for SpreadedOptionletTestUnderlying with fn smile_section_impl_time(
  self,
  option_time,
) raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    0.20,
    @curvebase.TermStructure::day_counter(self),
  )
}

///|
fn spreaded_test_null_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @time.NullCalendar::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
fn spreaded_test_weekends_calendar() -> @time.Calendar {
  let implementation : &@time.CalendarImpl = @calendars.WeekendsOnly::new()
  @time.Calendar::new(implementation=Some(implementation))
}

///|
test "spreaded optionlet accessors follow relinked handles and report empty handles" {
  let first_day_counter = @daycounters.Actual360::new().to_day_counter()
  let second_day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let first_max_date = @time.Date::new(2028, 1, 2)
  let second_max_date = @time.Date::new(2031, 6, 15)
  let first = spreaded_optionlet_test_underlying(
    first_max_date,
    spreaded_test_null_calendar(),
    @time.Following,
    first_day_counter,
    10.0,
    20.0,
    @volatility.ShiftedLognormal,
    0.0,
  )
  let second = spreaded_optionlet_test_underlying(
    second_max_date,
    spreaded_test_weekends_calendar(),
    @time.ModifiedFollowing,
    second_day_counter,
    30.0,
    50.0,
    @volatility.Normal,
    0.15,
  )
  let base_handle : @observe.Handle[&@optionlet.OptionletVolatilityStructure] = @observe.Handle::new(fn(
      value,
    ) {
      @observe.Observable::node(value)
    },
  )
  base_handle.link_to(Some(first))
  let spreaded = @optionlet.SpreadedOptionletVolatility::new(
    base_handle,
    @quotes.make_quote_handle(0.01),
  )

  base_handle.link_to(None)
  assert_true(
    (Ok(spreaded.day_counter_checked()) catch { error => Err(error) }) is Err(_),
  )
  assert_true(
    (Ok(spreaded.calendar_checked()) catch { error => Err(error) }) is Err(_),
  )
  assert_true(
    (Ok(spreaded.max_date_checked()) catch { error => Err(error) }) is Err(_),
  )
  assert_true(
    (Ok(spreaded.business_day_convention_checked()) catch {
      error => Err(error)
    })
    is Err(_),
  )
  assert_true(
    (Ok(spreaded.min_strike_checked()) catch { error => Err(error) }) is Err(_),
  )
  assert_true(
    (Ok(spreaded.max_strike_checked()) catch { error => Err(error) }) is Err(_),
  )
  assert_true(
    (Ok(spreaded.volatility_type_checked()) catch { error => Err(error) })
    is Err(_),
  )
  assert_true(
    (Ok(spreaded.displacement_checked()) catch { error => Err(error) })
    is Err(_),
  )
  assert_true(
    @optionlet.OptionletVolatilityStructure::volatility_type(spreaded) ==
    @volatility.ShiftedLognormal,
  )
  assert_eq(
    @optionlet.OptionletVolatilityStructure::displacement(spreaded),
    0.0,
  )

  base_handle.link_to(Some(second))
  assert_true(
    @curvebase.TermStructure::day_counter(spreaded).equal(second_day_counter),
  )
  assert_true(
    @curvebase.TermStructure::day_counter(spreaded).not_equal(first_day_counter),
  )
  assert_eq(
    @curvebase.TermStructure::calendar(spreaded).name(),
    @curvebase.TermStructure::calendar(second).name(),
  )
  assert_true(
    @curvebase.TermStructure::calendar(spreaded).name() !=
    @curvebase.TermStructure::calendar(first).name(),
  )
  assert_eq(@curvebase.TermStructure::max_date(spreaded), second_max_date)
  assert_true(@curvebase.TermStructure::max_date(spreaded) != first_max_date)
  assert_true(
    @volatility.VolatilityTermStructure::business_day_convention(spreaded) ==
    @time.ModifiedFollowing,
  )
  assert_true(
    @volatility.VolatilityTermStructure::business_day_convention(spreaded) !=
    @time.Following,
  )
  assert_eq(@volatility.VolatilityTermStructure::min_strike(spreaded), 30.0)
  assert_true(@volatility.VolatilityTermStructure::min_strike(spreaded) != 10.0)
  assert_eq(@volatility.VolatilityTermStructure::max_strike(spreaded), 50.0)
  assert_true(@volatility.VolatilityTermStructure::max_strike(spreaded) != 20.0)
  assert_true(
    @optionlet.OptionletVolatilityStructure::volatility_type(spreaded) ==
    @volatility.Normal,
  )
  assert_eq(
    @optionlet.OptionletVolatilityStructure::displacement(spreaded),
    0.15,
  )
}
