// Regression coverage for the Gsr model's MoonBit entry points.

///|
fn gsr_test_curve(date : @time.Date) -> &@yield.YieldTermStructure raise {
  @yield.FlatForward::with_rate(
    date,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
}

///|
fn gsr_test_curve_handle(
  date : @time.Date,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(gsr_test_curve(date)))
  handle
}

///|
test "Gsr constructors keep a single reversion across a volatility step" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = gsr_test_curve_handle(today)
    let dates = [today.add_days(365)]
    let vols = [
      @quotes.make_quote_handle(0.01),
      @quotes.make_quote_handle(0.02),
    ]
    let rev = @quotes.make_quote_handle(0.03)
    let models = [
      @onefactormodels.Gsr::new(curve, dates, [0.01, 0.02], 0.03),
      @onefactormodels.Gsr::with_reversions(curve, dates, [0.01, 0.02], [0.03]),
      @onefactormodels.Gsr::with_quote_handles(curve, dates, vols, rev),
      @onefactormodels.Gsr::with_quote_handles_and_reversions(
        curve,
        dates,
        vols,
        [rev],
      ),
    ]
    let expected_reversion = @linear_algebra.QlArray::from_iter([0.03].iter())
    for model in models {
      assert_true(model.reversion() == expected_reversion)
      assert_eq(model.fixed_reversions(), [true, false, false])
      let gaussian : &@onefactormodels.Gaussian1dModel = model
      let process = gaussian.state_process()
      assert_eq(process.diffusion(0.5, 0.0), 0.01)
      assert_eq(process.diffusion(1.5, 0.0), 0.02)
      assert_true(
        (process.drift(1.5, 1.0) - process.drift(1.5, 0.0) + 0.03).abs() <
        1.0e-14,
      )
    }
    dates[0] = today
    for model in models {
      let gaussian : &@onefactormodels.Gaussian1dModel = model
      assert_true(gaussian.zerobond(2.0, time=0.5) > 0.0)
    }
  })
}

///|
test "Gsr refreshes quote groups before parameter reads and on the saved process" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = gsr_test_curve_handle(today)
    let dates = [today.add_days(365)]
    let vol = @quotes.make_quote_handle(0.01)
    let rev = @quotes.SimpleQuote::new(Some(0.03))
    let vols = [vol, @quotes.make_quote_handle(0.02)]
    let revs = [@quotes.quote_handle(rev), @quotes.make_quote_handle(0.04)]
    let model = @onefactormodels.Gsr::with_quote_handles_and_reversions(
      curve, dates, vols, revs,
    )
    let gaussian : &@onefactormodels.Gaussian1dModel = model
    let saved = gaussian.state_process()
    let node = @observe.Observable::node(saved)
    let params = @linear_algebra.QlArray::from_iter(
      [0.03, 0.06, 0.01, 0.05].iter(),
    )
    let revision_before_params = node.verify()
    @models.CalibratedModel::set_params(model, params)
    assert_eq(node.verify(), revision_before_params)
    assert_eq(saved.diffusion(1.5, 0.0), 0.05)

    let revision_before_quote = node.verify()
    dates[0] = today
    vols.clear()
    revs[0] = @quotes.make_quote_handle(1.0)
    vol.link_to(Some(@quotes.SimpleQuote::new(Some(0.015))))
    rev.set_value(0.035)
    assert_true(node.verify() > revision_before_quote)
    assert_true(
      model.volatility() ==
      @linear_algebra.QlArray::from_iter([0.015, 0.02].iter()),
    )
    assert_true(
      model.reversion() ==
      @linear_algebra.QlArray::from_iter([0.035, 0.04].iter()),
    )
    assert_true(
      @models.CalibratedModel::params(model) ==
      @linear_algebra.QlArray::from_iter([0.035, 0.04, 0.015, 0.02].iter()),
    )
    assert_eq(saved.diffusion(0.5, 0.0), 0.015)
    assert_eq(saved.diffusion(1.5, 0.0), 0.02)
    assert_true(
      (saved.drift(1.5, 1.0) - saved.drift(1.5, 0.0) + 0.04).abs() < 1.0e-14,
    )

    let revision_before_curve = node.verify()
    curve.link_to(Some(gsr_test_curve(today.add_days(180))))
    assert_true(node.verify() > revision_before_curve)
    assert_eq(saved.diffusion(0.75, 0.0), 0.015)
    assert_true(gaussian.zerobond(2.0, time=0.5) > 0.0)
    assert_eq(saved.diffusion(0.75, 0.0), 0.02)
    assert_true(gaussian.numeraire(0.5) > 0.0)
    let rev_before = node.verify()
    @observe.LazyObjectBehavior::update(model)
    assert_true(node.verify() > rev_before)
    @models.CalibratedModel::update(model)
    assert_eq(saved.diffusion(0.75, 0.0), 0.02)
  })
}

///|
test "Gsr keeps the last step times until the model recalculates" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = gsr_test_curve_handle(today)
    let model = @onefactormodels.Gsr::new(
      curve,
      [today.add_days(365)],
      [0.01, 0.02],
      0.03,
    )
    let gaussian : &@onefactormodels.Gaussian1dModel = model
    let saved = gaussian.state_process()
    let bond = gaussian.zerobond(2.0, time=0.75, y=1.0)
    let numeraire = gaussian.numeraire(0.75, y=1.0)
    let drift = saved.drift(0.75, 0.0)
    let expectation = saved.expectation(0.0, 0.0, 0.75)
    let variance = saved.variance(0.0, 0.0, 0.75)
    let deviation = saved.std_deviation(0.0, 0.0, 0.75)
    @observe.LazyObjectBehavior::freeze(model)
    curve.link_to(Some(gsr_test_curve(today.add_days(180))))
    assert_eq(saved.diffusion(0.75, 0.0), 0.01)
    assert_eq(saved.drift(0.75, 0.0), drift)
    assert_eq(saved.expectation(0.0, 0.0, 0.75), expectation)
    assert_eq(saved.variance(0.0, 0.0, 0.75), variance)
    assert_eq(saved.std_deviation(0.0, 0.0, 0.75), deviation)
    assert_eq(gaussian.zerobond(2.0, time=0.75, y=1.0), bond)
    assert_eq(gaussian.numeraire(0.75, y=1.0), numeraire)
    @observe.LazyObjectBehavior::recalculate(model)
    assert_eq(saved.diffusion(0.75, 0.0), 0.02)
    assert_true(saved.variance(0.0, 0.0, 0.75) > variance)
  })
}

///|
test "Gsr recalculates step times even when the curve handle revision is unchanged" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let moving_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.02,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let curve = @observe.Handle::new(curve => @observe.Observable::node(curve))
    curve.link_to(Some(moving_curve), register_as_observer=false)
    let model = @onefactormodels.Gsr::new(
      curve,
      [today.add_days(365)],
      [0.01, 0.02],
      0.03,
    )
    let gaussian : &@onefactormodels.Gaussian1dModel = model
    let saved = gaussian.state_process()
    let _ = gaussian.zerobond(2.0)
    let node = @observe.Observable::node(curve)
    let revision = node.verify()
    @observe.Settings::set(evaluation_date=Some(today.add_days(180)))
    assert_eq(node.verify(), revision)
    assert_eq(saved.diffusion(0.75, 0.0), 0.01)
    @observe.LazyObjectBehavior::recalculate(model)
    assert_eq(saved.diffusion(0.75, 0.0), 0.02)
  })
}

///|
test "Gsr notifies the saved process for evaluation date changes but not parameter writes" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = gsr_test_curve_handle(today)
    let model = @onefactormodels.Gsr::new(curve, [], [0.01], 0.03)
    let gaussian : &@onefactormodels.Gaussian1dModel = model
    let process_node = @observe.Observable::node(gaussian.state_process())
    let model_node = @observe.Observable::node(model)
    let curve_node = @observe.Observable::node(curve)
    let curve_revision = curve_node.verify()
    let process_revision = process_node.verify()
    @observe.Settings::set(evaluation_date=Some(today.add_days(1)))
    assert_eq(curve_node.verify(), curve_revision)
    let updated_revision = process_node.verify()
    assert_true(updated_revision > process_revision)
    let model_revision = model_node.verify()
    @models.CalibratedModel::set_params(
      model,
      @models.CalibratedModel::params(model),
    )
    assert_eq(process_node.verify(), updated_revision)
    assert_true(model_node.verify() > model_revision)
  })
}

///|
test "Gsr numeraire horizon preserves the core expectation after refresh" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let curve = gsr_test_curve_handle(today)
    let model = @onefactormodels.Gsr::new(curve, [], [0.01], 0.03)
    let gaussian : &@onefactormodels.Gaussian1dModel = model
    let saved = gaussian.state_process()
    let expectation = saved.expectation(0.0, 0.0, 1.0)
    let drift = saved.drift(1.0, 0.0)
    let bond = gaussian.zerobond(5.0, time=1.0)
    model.set_numeraire_time(30.0)
    assert_eq(model.numeraire_time(), 30.0)
    assert_eq(saved.expectation(0.0, 0.0, 1.0), expectation)
    assert_true(saved.drift(1.0, 0.0) != drift)
    assert_eq(gaussian.zerobond(5.0, time=1.0), bond)
    assert_eq(gaussian.numeraire(1.0), gaussian.zerobond(30.0, time=1.0))
    @observe.LazyObjectBehavior::recalculate(model)
    @models.CalibratedModel::set_params(
      model,
      @linear_algebra.QlArray::from_iter([0.03, 0.02].iter()),
    )
    let reference = @onefactormodels.Gsr::new(curve, [], [0.02], 0.03)
    let reference_gaussian : &@onefactormodels.Gaussian1dModel = reference
    assert_eq(
      saved.expectation(0.0, 0.0, 1.0),
      reference_gaussian.state_process().expectation(0.0, 0.0, 1.0),
    )
    let outside_horizon = Ok(saved.diffusion(31.0, 0.0)) catch {
      error => Err(error)
    }
    assert_true(outside_horizon is Err(@base.QlError::Requirement(_)))
  })
}

///|
priv struct GsrCalibrationHelper {
  base : @models.BlackCalibrationHelperBase
}

///|
impl @observe.Observable for GsrCalibrationHelper with fn node(self) {
  self.base.lazy_base().node()
}

///|
impl @observe.LazyObjectBehavior for GsrCalibrationHelper with fn base(self) {
  self.base.lazy_base()
}

///|
impl @observe.LazyObjectBehavior for GsrCalibrationHelper with fn perform_calculations(
  _,
) {
  ()
}

///|
impl @models.CalibrationHelper for GsrCalibrationHelper with fn calibration_error(
  _,
) {
  0.0
}

///|
impl @models.BlackCalibrationHelper for GsrCalibrationHelper with fn black_helper_base(
  self,
) {
  self.base
}

///|
impl @models.BlackCalibrationHelper for GsrCalibrationHelper with fn model_value(
  _,
) {
  0.0
}

///|
impl @models.BlackCalibrationHelper for GsrCalibrationHelper with fn add_times_to(
  _,
  _,
) {
  ()
}

///|
impl @models.BlackCalibrationHelper for GsrCalibrationHelper with fn black_price(
  _,
  _,
) {
  0.0
}

///|
suberror GsrCalibrationStop {
  EarlyTermination
}

///|
priv struct GsrStoppingOptimizer(Unit)

///|
impl @optimization.OptimizationMethod for GsrStoppingOptimizer with fn minimize(
  _,
  _,
  _,
) {
  raise EarlyTermination
}

///|
test "Gsr iterative calibration preserves optimizer errors" {
  let today = @time.Date::new(2025, 1, 1)
  let model = @onefactormodels.Gsr::new(
    gsr_test_curve_handle(today),
    [],
    [0.01],
    0.03,
  )
  let helper : &@models.BlackCalibrationHelper = GsrCalibrationHelper::{
    base: @models.BlackCalibrationHelperBase::new(
      @quotes.make_quote_handle(0.20),
    ),
  }
  let helpers = [helper]
  let optimizer = GsrStoppingOptimizer(())
  let criteria = @optimization.EndCriteria::new(100, 10, 1.0e-8, 1.0e-8, 1.0e-8)
  let vols = Ok(
    model.calibrate_volatilities_iterative(helpers.view(), optimizer, criteria),
  ) catch {
    error => Err(error)
  }
  let reversions = Ok(
    model.calibrate_reversions_iterative(helpers.view(), optimizer, criteria),
  ) catch {
    error => Err(error)
  }
  assert_true(vols is Err(GsrCalibrationStop::EarlyTermination))
  assert_true(reversions is Err(GsrCalibrationStop::EarlyTermination))
}
