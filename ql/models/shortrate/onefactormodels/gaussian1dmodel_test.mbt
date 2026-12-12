// Ported from QuantLib v1.44 ql/models/shortrate/onefactormodels/gaussian1dmodel.cpp.

///|
priv struct GaussianTestModel {
  base : @onefactormodels.Gaussian1dModelBase
}

///|
impl @observe.Observable for GaussianTestModel with fn node(self) {
  self.base.lazy_object_base().node()
}

///|
impl @observe.LazyObjectBehavior for GaussianTestModel with fn base(self) {
  self.base.lazy_object_base()
}

///|
impl @observe.LazyObjectBehavior for GaussianTestModel with fn perform_calculations(
  self,
) raise {
  self.base.perform_calculations()
}

///|
impl @models.TermStructureConsistentModel for GaussianTestModel with fn term_structure_base(
  self,
) {
  self.base.term_structure_base()
}

///|
impl @onefactormodels.Gaussian1dModel for GaussianTestModel with fn gaussian1d_base(
  self,
) {
  self.base
}

///|
impl @onefactormodels.Gaussian1dModel for GaussianTestModel with fn numeraire_impl(
  _,
  _,
  _,
  _,
) {
  1.0
}

///|
impl @onefactormodels.Gaussian1dModel for GaussianTestModel with fn zerobond_impl(
  _,
  maturity,
  time,
  _,
  yts,
) raise {
  if yts.empty() {
    @math.exp(-0.01 * (maturity * maturity - time * time))
  } else {
    let curve = yts.get()
    curve.discount_time(maturity) / curve.discount_time(time)
  }
}

///|
fn gaussian_test_model(
  today : @time.Date,
) -> &@onefactormodels.Gaussian1dModel raise {
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.02, counter,
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let base = @onefactormodels.Gaussian1dModelBase::new(handle)
  let process : &@processes.StochasticProcess1D = @core.OrnsteinUhlenbeckProcess::new(
    0.0, 1.0,
  )
  base.set_state_process(Some(process))
  GaussianTestModel::{ base, }
}

///|
test "Gaussian swap rate and annuity use the requested tenor" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = gaussian_test_model(today)
    let fixing = @time.Date::new(2026, 1, 1)
    let one_year = @time.Period::new(1, @time.Years)
    let two_years = @time.Period::new(2, @time.Years)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let counter = @daycounters.Actual365Fixed::new().to_day_counter()
    let currency = @currencies.usd_currency()
    let ibor = @indexes.IborIndex::new(
      "Gaussian test Ibor",
      one_year,
      0,
      currency,
      calendar,
      @time.Unadjusted,
      false,
      counter,
    )
    let index : &@coupons_swaps.SwapIndex = @coupons_swaps.SwapIndexBase::new(
      "Gaussian test Swap",
      one_year,
      0,
      currency,
      calendar,
      one_year,
      @time.Unadjusted,
      counter,
      ibor,
    )
    let p1 = @math.exp(-0.01)
    let p2 = @math.exp(-0.04)
    let p3 = @math.exp(-0.09)
    let long_annuity = model.swap_annuity(fixing, two_years, swap_index=index)
    let long_rate = model.swap_rate(fixing, two_years, swap_index=index)
    let short_annuity = model.swap_annuity(fixing, one_year, swap_index=index)
    let short_rate = model.swap_rate(fixing, one_year, swap_index=index)
    assert_true((long_annuity - (p2 + p3)).abs() < 1.0e-12)
    assert_true((long_rate - (p1 - p3) / (p2 + p3)).abs() < 1.0e-12)
    assert_true((short_annuity - p2).abs() < 1.0e-12)
    assert_true((short_rate - (p1 - p2) / p2).abs() < 1.0e-12)
  })
}

///|
test "Gaussian conditional grid and constant bond option payoff" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = gaussian_test_model(today)
    let grid = model.y_grid(2.0, 2, maturity=2.0, time=1.0, y=1.0)
    assert_eq(grid.length(), 5)
    assert_true((grid[0] + @base.M_SQRT1_2).abs() < 1.0e-12)
    assert_true((grid[4] - 3.0 * @base.M_SQRT1_2).abs() < 1.0e-12)
    let expiry = @time.Date::new(2026, 1, 1)
    let maturity = @time.Date::new(2027, 1, 1)
    let strike = 0.9
    let expected = @math.exp(-0.03) - strike
    let actual = model.zerobond_option(
      @valuation.Call,
      expiry,
      expiry,
      maturity,
      strike,
      flat_payoff_extrapolation=true,
    )
    assert_true((actual - expected).abs() < 1.0e-12)
  })
}
