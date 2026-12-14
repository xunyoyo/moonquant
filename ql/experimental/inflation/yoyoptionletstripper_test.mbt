///|
priv struct TestYoYOptionletStripper {
  base : @inflation.YoYOptionletStripperBase
  mut slope : Double
}

///|
impl @inflation.YoYOptionletStripper for TestYoYOptionletStripper with fn base(
  self,
) {
  self.base
}

///|
impl @inflation.YoYOptionletStripper for TestYoYOptionletStripper with fn initialize(
  self,
  surface,
  pricer,
  slope,
) {
  self.base.price_surface_ = Some(surface)
  self.base.pricer_ = Some(pricer)
  self.base.lag_ = surface.observation_lag()
  self.base.frequency_ = surface.frequency()
  self.base.index_is_interpolated_ = surface.index_is_interpolated()
  self.slope = slope
}

///|
impl @inflation.YoYOptionletStripper for TestYoYOptionletStripper with fn min_strike(
  self,
) {
  @inflation.YoYOptionletStripper::strikes(self)[0]
}

///|
impl @inflation.YoYOptionletStripper for TestYoYOptionletStripper with fn max_strike(
  self,
) {
  let strikes = @inflation.YoYOptionletStripper::strikes(self)
  strikes[strikes.length() - 1]
}

///|
impl @inflation.YoYOptionletStripper for TestYoYOptionletStripper with fn strikes(
  self,
) {
  match self.base.price_surface_ {
    Some(surface) => surface.strikes()
    None => []
  }
}

///|
impl @inflation.YoYOptionletStripper for TestYoYOptionletStripper with fn slice(
  self,
  date,
) {
  guard self.base.price_surface_ is Some(surface) else {
    @base.ql_fail("stripper has not been initialized")
  }
  let time = @curvebase.TermStructure::time_from_reference(surface, date)
  let strikes = surface.strikes()
  (strikes, strikes.map(strike => strike + self.slope * time))
}

///|
test "Downstream YoY optionlet stripper implements the interface and shares base state" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let lag = @time.Period::new(3, @time.Months)
    let index = @inflation_term.YoYInflationIndex::new(
      "YoY stripper fixture",
      @inflation.GenericRegion::new().as_region(),
      false,
      @time.Monthly,
      lag,
      Default::default(),
    )
    let nominal : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
      @observe.Observable::node,
    )
    nominal.link_to(
      Some(@yield.FlatForward::with_rate(today, 0.0, day_counter)),
    )
    let maturities = [1, 2, 3].map(years => {
      @time.Period::new(years, @time.Years)
    })
    let surface = @inflation.InterpolatedYoYCapFloorTermPriceSurface::new(
      0U,
      lag,
      index,
      @inflation_term.Flat,
      nominal,
      day_counter,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      @time.Unadjusted,
      [0.02, 0.04],
      [0.0, 0.02],
      maturities,
      @linear_algebra.Matrix::from_rows([
        [350.0, 120.0, 140.0],
        [300.0, 40.0, 60.0],
      ]),
      @linear_algebra.Matrix::from_rows([
        [50.0, 20.0, 40.0],
        [100.0, 80.0, 100.0],
      ]),
    )
    let pricer = @inflation_engine.YoYInflationBachelierCapFloorEngine::new(
      index,
      @observe.Handle::new(@observe.Observable::node),
      nominal,
    )
    let base = @inflation.YoYOptionletStripperBase::new()
    let stripper : &@inflation.YoYOptionletStripper = TestYoYOptionletStripper::{
      base,
      slope: 0.0,
    }
    assert_true(stripper.base().price_surface_ is None)
    assert_true(stripper.base().pricer_ is None)
    let uninitialized = Ok(stripper.slice(today)) catch { error => Err(error) }
    assert_true(uninitialized is Err(@base.QlError::Failure(_)))
    let slope = 0.005
    stripper.initialize(surface, pricer, slope)
    assert_true(base.pricer_ is Some(_))
    assert_true(base.lag_ == lag)
    assert_true(base.frequency_ == @time.Monthly)
    assert_false(base.index_is_interpolated_)
    assert_eq(stripper.min_strike(), 0.0)
    assert_eq(stripper.max_strike(), 0.04)
    assert_eq(stripper.strikes(), [0.0, 0.02, 0.04])
    let (strikes, vols) = stripper.slice(today.add_days(365))
    assert_eq(strikes, stripper.strikes())
    assert_eq(vols, [slope, 0.02 + slope, 0.04 + slope])
  })
}
