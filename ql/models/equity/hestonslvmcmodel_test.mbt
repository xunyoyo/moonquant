///|
priv struct SlvTestBrownianFactory {
  mut creations : Int32
  mut fail_calibration : Bool
}

///|
priv struct SlvTestBrownianGenerator {
  mut path : Int32
  mut step : Int32
  fail_calibration : Bool
}

///|
impl @marketmodels.BrownianGeneratorFactory for SlvTestBrownianFactory with fn create(
  self,
  factors,
  steps,
) raise {
  assert_eq(factors, 2)
  assert_eq(steps, 2)
  self.creations += 1
  let generator : SlvTestBrownianGenerator = {
    path: -1,
    step: 2,
    fail_calibration: self.fail_calibration,
  }
  generator
}

///|
impl @marketmodels.BrownianGenerator for SlvTestBrownianGenerator with fn number_of_factors(
  _self,
) {
  2
}

///|
impl @marketmodels.BrownianGenerator for SlvTestBrownianGenerator with fn number_of_steps(
  _self,
) {
  2
}

///|
impl @marketmodels.BrownianGenerator for SlvTestBrownianGenerator with fn next_path(
  self,
) raise {
  assert_eq(self.step, 2)
  self.path += 1
  self.step = 0
  1.0
}

///|
impl @marketmodels.BrownianGenerator for SlvTestBrownianGenerator with fn next_step(
  self,
  factors,
) raise {
  assert_true(self.path >= 0 && self.path < 3 && self.step < 2)
  if self.fail_calibration && self.path == 1 {
    @base.ql_fail("test generator failed")
  }
  let path = self.path.to_double()
  factors[0] = path - 1.0 + self.step.to_double() * 0.25
  factors[1] = (path - 1.0) * 0.2
  self.step += 1
  1.0
}

///|
fn slv_test_model(
  today : @time.Date,
) -> (
  @equity.HestonSLVMCModel,
  SlvTestBrownianFactory,
  @observe.Handle[&@equityfx.LocalVolTermStructure],
  @equity.HestonModel,
) raise {
  let maturity = @time.Date::new(2026, 1, 1)
  let rate = @quotes.SimpleQuote::new(Some(0.0))
  let risk_free = test_curve_handle(today, rate)
  let day_counter = @curvebase.TermStructure::day_counter(risk_free.get())
  let heston_model = @equity.HestonModel::new(
    @heston.HestonProcess::new(
      risk_free,
      risk_free,
      @quotes.make_quote_handle(100.0),
      0.04,
      2.0,
      0.04,
      0.2,
      0.0,
    ),
  )
  let heston_handle : @observe.Handle[@equity.HestonModel] = @observe.Handle::new(h => {
      @observe.Observable::node(h)
    },
  )
  heston_handle.link_to(Some(heston_model))
  let target = @equityfx.LocalConstantVol::new(today, 0.3, day_counter)
  let local_vol : @observe.Handle[&@equityfx.LocalVolTermStructure] = @observe.Handle::new(v => {
      @observe.Observable::node(v)
    },
  )
  local_vol.link_to(Some(target))
  let factory : SlvTestBrownianFactory = {
    creations: 0,
    fail_calibration: false,
  }
  let model = @equity.HestonSLVMCModel::new(
    local_vol,
    heston_handle,
    factory,
    maturity,
    time_steps_per_year=2,
    n_bins=2,
    calibration_paths=3,
    mixing_factor=0.75,
  )
  (model, factory, local_vol, heston_model)
}

///|
test "Heston SLV calibration estimates leverage by bin and refreshes its cache" {
  let today = @time.Date::new(2025, 1, 1)
  let (model, factory, local_vol, heston_model) = slv_test_model(today)
  let day_counter = @curvebase.TermStructure::day_counter(model.local_vol())
  assert_true(physical_equal(model.heston_process(), heston_model.process()))
  assert_eq(model.local_vol().local_vol_time(0.0, 100.0), 0.3)
  @observe.LazyObjectBehavior::freeze(model)
  assert_true(model.leverage_function() is None)
  assert_eq(factory.creations, 0)
  @observe.LazyObjectBehavior::unfreeze(model)
  guard model.leverage_function() is Some(surface) else {
    fail("missing leverage surface")
  }
  assert_true(
    (surface.local_vol_time(0.0, 100.0, extrapolate=true) - 1.5).abs() < 1.0e-12,
  )

  // At time zero the leverage is constant. Independently evolve each of the
  // three initial particles, then check the two bin midpoints and means.
  let constant = @equityfx.LocalConstantVol::new(today, 1.5, day_counter)
  let process : &@stochastic.StochasticProcess = @heston.HestonSLVProcess::new(
    heston_model.process(),
    constant,
    mixing_factor=0.75,
  )
  let initial = process.initial_values()
  let evolved = []
  for dw in [[-1.0, -0.2], [0.0, 0.0], [1.0, 0.2]] {
    evolved.push(
      process.evolve(
        0.0,
        initial,
        0.5,
        @linear_algebra.QlArray::from_iter(dw.iter()),
      ),
    )
  }
  assert_true(evolved[0][0] < evolved[1][0] && evolved[1][0] < evolved[2][0])
  let lower_strike = 0.5 * (evolved[0][0] + evolved[1][0])
  let lower = 0.3 / (0.5 * (evolved[0][1] + evolved[1][1])).sqrt()
  let upper = 0.3 / evolved[2][1].sqrt()
  assert_true(
    (surface.local_vol_time(0.5, lower_strike, extrapolate=true) - lower).abs() <
    1.0e-12,
  )
  assert_true(
    (surface.local_vol_time(0.5, evolved[2][0], extrapolate=true) - upper).abs() <
    1.0e-12,
  )
  assert_true(surface.local_vol_time(1.0, 100.0, extrapolate=true) > 0.0)
  ignore(model.leverage_function())
  assert_eq(factory.creations, 1)

  local_vol.link_to(
    Some(@equityfx.LocalConstantVol::new(today, 0.4, day_counter)),
  )
  guard model.leverage_function() is Some(refreshed) else {
    fail("missing recalibrated leverage surface")
  }
  assert_eq(factory.creations, 2)
  assert_eq(refreshed.local_vol_time(0.0, 100.0, extrapolate=true), 2.0)
}

///|
fn slv_test_initial_leverage(model : @equity.HestonSLVMCModel) -> Double raise {
  guard model.leverage_function() is Some(surface) else {
    fail("missing leverage surface")
  }
  surface.local_vol_time(0.0, 100.0, extrapolate=true)
}

///|
test "Heston SLV frozen queries see the surface written by a failed calibration" {
  let today = @time.Date::new(2025, 1, 1)
  let (model, factory, local_vol, _) = slv_test_model(today)
  let day_counter = @curvebase.TermStructure::day_counter(model.local_vol())
  factory.fail_calibration = true
  let first = Ok(model.leverage_function()) catch { error => Err(error) }
  assert_true(first is Err(@base.QlError::Failure("test generator failed")))
  @observe.LazyObjectBehavior::freeze(model)
  assert_true((slv_test_initial_leverage(model) - 1.5).abs() < 1.0e-12)
  assert_eq(factory.creations, 1)
  @observe.LazyObjectBehavior::unfreeze(model)

  factory.fail_calibration = false
  local_vol.link_to(
    Some(@equityfx.LocalConstantVol::new(today, 0.4, day_counter)),
  )
  assert_eq(slv_test_initial_leverage(model), 2.0)
  assert_eq(factory.creations, 2)

  local_vol.link_to(
    Some(@equityfx.LocalConstantVol::new(today, 0.5, day_counter)),
  )
  factory.fail_calibration = true
  let result = Ok(model.leverage_function()) catch { error => Err(error) }
  assert_true(result is Err(@base.QlError::Failure("test generator failed")))
  @observe.LazyObjectBehavior::freeze(model)
  assert_eq(slv_test_initial_leverage(model), 2.5)
  assert_eq(factory.creations, 3)

  local_vol.link_to(
    Some(@equityfx.LocalConstantVol::new(today, 0.25, day_counter)),
  )
  let forced = Ok(@observe.LazyObjectBehavior::recalculate(model)) catch {
    error => Err(error)
  }
  assert_true(forced is Err(@base.QlError::Failure("test generator failed")))
  assert_eq(slv_test_initial_leverage(model), 1.25)
  assert_eq(factory.creations, 4)

  // An error before surface construction leaves the most recently stored surface.
  local_vol.reset()
  let early = Ok(@observe.LazyObjectBehavior::recalculate(model)) catch {
    error => Err(error)
  }
  assert_true(early is Err(@base.QlError::Failure("empty handle")))
  assert_eq(slv_test_initial_leverage(model), 1.25)
  assert_eq(factory.creations, 4)

  local_vol.link_to(
    Some(@equityfx.LocalConstantVol::new(today, 0.5, day_counter)),
  )
  @observe.LazyObjectBehavior::unfreeze(model)
  factory.fail_calibration = false
  assert_eq(slv_test_initial_leverage(model), 2.5)
  assert_eq(factory.creations, 5)
}
