///|
struct TestCallableBondVol {
  state : @callablebonds.CallableBondVolatilityStructureBase
  max_date : @time.Date
}

///|
impl @observe.Observable for TestCallableBondVol with fn node(self) {
  self.state.term_structure().node
}

///|
impl @curvebase.TermStructure for TestCallableBondVol with fn base(self) {
  self.state.term_structure()
}

///|
impl @curvebase.TermStructure for TestCallableBondVol with fn max_date(self) {
  self.max_date
}

///|
impl @callablebonds.CallableBondVolatilityStructure for TestCallableBondVol with fn callable_bond_base(
  self,
) {
  self.state
}

///|
impl @callablebonds.CallableBondVolatilityStructure for TestCallableBondVol with fn max_bond_tenor_parts(
  _,
) {
  (5, @time.Years)
}

///|
impl @callablebonds.CallableBondVolatilityStructure for TestCallableBondVol with fn min_strike(
  _,
) {
  0.0
}

///|
impl @callablebonds.CallableBondVolatilityStructure for TestCallableBondVol with fn max_strike(
  _,
) {
  0.1
}

///|
impl @callablebonds.CallableBondVolatilityStructure for TestCallableBondVol with fn volatility_impl(
  _,
  option_time,
  bond_length,
  strike,
) {
  0.1 + option_time * 0.01 + bond_length * 0.01 + strike
}

///|
impl @callablebonds.CallableBondVolatilityStructure for TestCallableBondVol with fn smile_section_impl(
  self,
  option_time,
  bond_length,
) raise @base.QlError {
  @volatility.FlatSmileSection::with_exercise_time(
    option_time,
    0.1 + bond_length * 0.01,
    @curvebase.TermStructure::day_counter(self),
  )
}

///|
fn fixed_callable_vol() -> &@callablebonds.CallableBondVolatilityStructure raise @base.QlError {
  let reference = @time.Date::new(2024, 1, 1)
  let concrete : TestCallableBondVol = {
    state: @callablebonds.CallableBondVolatilityStructureBase::with_reference_date(
      reference,
      calendar=@time.Calendar::new(
        implementation=Some(@time.NullCalendar::new()),
      ),
      day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
    ),
    max_date: @time.Date::new(2027, 1, 1),
  }
  concrete
}

///|
test "callable bond volatility overloads and date conversion" {
  let surface = fixed_callable_vol()
  let option_date = @time.Date::new(2025, 1, 1)
  let option_tenor = @time.Period::new(1, @time.Years)
  let bond_tenor = @time.Period::new(2, @time.Years)
  assert_eq(surface.business_day_convention(), @time.Following)
  assert_eq(surface.option_date_from_tenor(option_tenor), option_date)
  let (t, length) = surface.convert_dates(option_date, bond_tenor)
  assert_eq(t, 366.0 / 365.0)
  assert_eq(length, 2.0)
  assert_eq(surface.max_bond_length(), 1827.0 / 365.0)
  let vol = 0.1 + t * 0.01 + length * 0.01 + 0.05
  assert_eq(surface.volatility_time_length(t, length, 0.05), vol)
  assert_eq(surface.volatility_date_tenor(option_date, bond_tenor, 0.05), vol)
  assert_eq(
    surface.volatility_period_tenor(option_tenor, bond_tenor, 0.05),
    vol,
  )
  let variance = vol * vol * t
  assert_eq(surface.black_variance_time_length(t, length, 0.05), variance)
  assert_eq(
    surface.black_variance_date_tenor(option_date, bond_tenor, 0.05),
    variance,
  )
  assert_eq(
    surface.black_variance_period_tenor(option_tenor, bond_tenor, 0.05),
    variance,
  )
  let smile = surface.smile_section_date_tenor(option_date, bond_tenor)
  assert_eq(smile.exercise_time(), t)
  assert_eq(smile.volatility(0.05), 0.1 + 2.0 * 0.01)
  let tenor_smile = surface.smile_section_period_tenor(option_tenor, bond_tenor)
  assert_eq(tenor_smile.exercise_time(), t)
  assert_eq(tenor_smile.volatility(0.05), smile.volatility(0.05))
  let returned_tenor = surface.max_bond_tenor()
  returned_tenor.mul_assign(2)
  assert_eq(surface.max_bond_tenor().length(), 5)
}

///|
test "callable bond volatility limits and extrapolation" {
  let surface = fixed_callable_vol()
  let zero = @time.Period::new(0, @time.Years)
  let long = @time.Period::new(6, @time.Years)
  let date = @time.Date::new(2025, 1, 1)
  let result = Ok(
    surface.volatility_time_length(-1.0, 1.0, 0.05, extrapolate=true),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  let result = Ok(
    surface.volatility_time_length(1.0, -1.0, 0.05, extrapolate=true),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  assert_eq(surface.volatility_time_length(1.0, 0.0, 0.05), 0.1 + 0.01 + 0.05)
  let result = Ok(
    surface.volatility_date_tenor(date, zero, 0.05, extrapolate=true),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  let result = Ok(surface.volatility_date_tenor(date, long, 0.05)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  let result = Ok(surface.black_variance_time_length(5.0, 1.0, 0.05)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  let result = Ok(surface.volatility_time_length(1.0, 6.0, 0.05)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  let result = Ok(surface.volatility_time_length(1.0, 1.0, 0.2)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
  let explicit = surface.volatility_time_length(5.0, 6.0, 0.2, extrapolate=true)
  @curvebase.TermStructure::enable_extrapolation(surface)
  assert_eq(surface.volatility_time_length(5.0, 6.0, 0.2), explicit)
  @curvebase.TermStructure::disable_extrapolation(surface)
  // The smile path converts dates without applying the volatility range checks.
  let smile = surface.smile_section_date_tenor(
    @time.Date::new(2028, 1, 1),
    long,
  )
  assert_true(smile.exercise_time() > 3.0)
  let result = Ok(surface.smile_section_date_tenor(date, zero)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.Requirement(_)))
}

///|
test "callable bond volatility moving reference date" {
  @observe.with_saved_settings(() => {
    let first = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(first))
    let fixture : TestCallableBondVol = {
      state: @callablebonds.CallableBondVolatilityStructureBase::with_settlement_days(
        2,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        day_counter=@daycounters.Actual365Fixed::new().to_day_counter(),
        business_day_convention=@time.Unadjusted,
      ),
      max_date: @time.Date::new(2027, 1, 1),
    }
    let surface : &@callablebonds.CallableBondVolatilityStructure = fixture
    assert_eq(surface.business_day_convention(), @time.Unadjusted)
    let tenor = @time.Period::new(1, @time.Years)
    assert_eq(
      surface.option_date_from_tenor(tenor),
      @time.Date::new(2025, 1, 3),
    )
    @observe.Settings::set(evaluation_date=Some(first.add_days(1)))
    assert_eq(
      surface.option_date_from_tenor(tenor),
      @time.Date::new(2025, 1, 4),
    )
  })
}
