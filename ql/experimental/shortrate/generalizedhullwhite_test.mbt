// Supplemental tests for the QuantLib v1.44 generalized Hull-White model.

///|
test "linear-flat interpolation retains samples and integrates the endpoint segment" {
  let samples = [1.0, 3.0]
  let interpolation = @shortrate.LinearFlatInterpolation::new(
    [0.0, 1.0],
    samples,
  )
  assert_false(interpolation.allows_extrapolation())
  assert_eq(interpolation.call(2.0, allow_extrapolation=true), 3.0)
  interpolation.enable_extrapolation()
  assert_eq(interpolation.primitive(2.0), 6.0)
  assert_eq(interpolation.derivative(1.0), 2.0)
  assert_eq(interpolation.derivative(2.0), 0.0)
  samples[1] = 5.0
  interpolation.update()
  assert_eq(interpolation.value(0.5), 3.0)
}

///|
test "interpolation parameter reset preserves the supplied interpolator" {
  let parameter = @shortrate.InterpolationParameter::new(1)
  let interp = @interpolations.BackwardFlat::interpolate([0.0, 1.0], [2.0, 7.0])
  @models.ParameterLike::set_param(parameter, 0, 42.0)
  parameter.reset(interp)
  assert_eq(@models.ParameterLike::value(parameter, 0.5), 7.0)
  let constant = @shortrate.LinearFlatInterpolation::new([0.0], [4.0])
  constant.enable_extrapolation()
  assert_singleton_interval_error(() => constant.primitive(2.0), "primitive")
  assert_eq(constant.second_derivative(2.0), 0.0)
  parameter.reset(constant.interpolation())
  assert_eq(@models.ParameterLike::value(parameter, 2.0), 4.0)
}

///|
fn assert_singleton_interval_error(
  query : () -> Double raise,
  operation : String,
) -> Unit raise {
  let result = Ok(query()) catch { error => Err(error) }
  match result {
    Err(@base.QlError::Failure(message)) => {
      assert_true(message.contains("LinearFlatInterpolation::" + operation))
      assert_true(message.contains("single knot"))
    }
    _ => fail("expected QlError from " + operation)
  }
}

///|
priv struct HullWhiteTestInterpolation {
  interpolation : @interpolations.Interpolation
  scale_from_inputs : () -> Double raise @base.QlError
  validate_value : (Double, Double) -> Unit raise @base.QlError
  mut scale : Double
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn update(
  self,
) {
  self.scale = (self.scale_from_inputs)()
  self.interpolation.update()
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn x_min(
  self,
) {
  self.interpolation.x_min() catch {
    _ => abort("missing test knots")
  }
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn x_max(
  self,
) {
  self.interpolation.x_max() catch {
    _ => abort("missing test knots")
  }
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn x_values(
  self,
) {
  self.interpolation.x_values() catch {
    _ => abort("missing test knots")
  }
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn y_values(
  self,
) {
  self.interpolation.y_values() catch {
    _ => abort("missing test samples")
  }
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn is_in_range(
  self,
  x,
) {
  self.interpolation.is_in_range(x) catch {
    _ => false
  }
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn value(
  self,
  x,
) {
  let value = self.scale * self.interpolation.call(x)
  (self.validate_value)(x, value)
  value
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn primitive(
  self,
  x,
) {
  self.scale * self.interpolation.primitive(x)
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn derivative(
  self,
  x,
) {
  self.scale * self.interpolation.derivative(x)
}

///|
impl @interpolations.InterpolationImpl for HullWhiteTestInterpolation with fn second_derivative(
  self,
  x,
) {
  self.scale * self.interpolation.second_derivative(x)
}

///|
fn hull_white_test_factory(
  retained : Array[@interpolations.Interpolation],
  scale_from_inputs : () -> Double raise @base.QlError,
  validate_value~ : (Double, Double) -> Unit raise @base.QlError = (_, _) => (),
) -> @interpolations.InterpolationFactory {
  @interpolations.InterpolationFactory::without_update_flag((x, y) => {
    let wrapped = hull_white_test_interpolation(
      x,
      y,
      scale_from_inputs,
      validate_value~,
      update=true,
    )
    retained.push(wrapped)
    wrapped
  })
}

///|
fn hull_white_test_interpolation(
  x : Array[Double],
  y : Array[Double],
  scale_from_inputs : () -> Double raise @base.QlError,
  validate_value~ : (Double, Double) -> Unit raise @base.QlError = (_, _) => (),
  update~ : Bool,
) -> @interpolations.Interpolation raise @base.QlError {
  let interpolation = @interpolations.Linear::interpolate(x, y, update=false)
  interpolation.enable_extrapolation()
  let implementation : &@interpolations.InterpolationImpl = HullWhiteTestInterpolation::{
    interpolation,
    scale_from_inputs,
    validate_value,
    scale: 1.0,
  }
  let wrapped = @interpolations.Interpolation::new(
    implementation=Some(implementation),
  )
  if update {
    wrapped.update()
  }
  wrapped
}

///|
test "set_params refreshes retained speed and volatility interpolators and propagates update errors" {
  let today = @time.Date::new(2026, 1, 15)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let knots = [today, today.add_days(365)]
  let retained = []
  let mut reject = ""
  let speed_factory = hull_white_test_factory(retained, () => {
    if reject == "speed" {
      @base.ql_fail("speed rejected")
    }
    1.0
  })
  let vol_factory = hull_white_test_factory(retained, () => {
    if reject == "volatility" {
      @base.ql_fail("volatility rejected")
    }
    1.0
  })
  let model = @shortrate.GeneralizedHullWhite::with_interpolations(
    handle,
    knots,
    knots,
    [0.1, 0.3],
    [0.01, 0.03],
    speed_factory,
    vol_factory,
  )
  assert_eq(retained[0].call(0.5), 0.2)
  @testkit.assert_close_fraction(retained[1].call(0.5), 0.02, 1.0e-14)
  let params = @linear_algebra.QlArray::from_iter([0.2, 0.6, 0.02, 0.06].iter())
  @models.CalibratedModel::set_params(model, params)
  assert_eq(retained[0].call(0.5), 0.4)
  @testkit.assert_close_fraction(retained[1].call(0.5), 0.04, 1.0e-14)
  for coefficient in ["speed", "volatility"] {
    reject = coefficient
    let result = Ok(@models.CalibratedModel::set_params(model, params)) catch {
      error => Err(error)
    }
    match result {
      Err(@base.QlError::Failure(message)) =>
        assert_eq(message, coefficient + " rejected")
      _ => fail("expected synchronous interpolation update failure")
    }
    reject = ""
    @models.CalibratedModel::set_params(model, params)
    assert_eq(retained[0].call(0.5), 0.4)
    @testkit.assert_close_fraction(retained[1].call(0.5), 0.04, 1.0e-14)
  }
}

///|
test "set_params propagates failures while evaluating the fitting coefficients at zero" {
  let today = @time.Date::new(2026, 1, 15)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let knots = [today.add_days(365), today.add_days(730)]
  let retained = []
  let speed_factory = hull_white_test_factory(retained, () => 1.0, validate_value=(
    time,
    value,
  ) => if time == 0.0 && value < 0.0 { @base.ql_fail("negative speed at zero") })
  let vol_factory = hull_white_test_factory(retained, () => 1.0, validate_value=(
    time,
    value,
  ) => {
    if time == 0.0 && value < 0.0 {
      @base.ql_fail("negative volatility at zero")
    }
  })
  let model = @shortrate.GeneralizedHullWhite::with_interpolations(
    handle,
    knots,
    knots,
    [0.02, 0.02],
    [0.02, 0.02],
    speed_factory,
    vol_factory,
  )
  for
    (values, message) in [
      ([0.02, 0.06, 0.02, 0.02], "negative speed at zero"),
      ([0.02, 0.02, 0.02, 0.06], "negative volatility at zero"),
      ([0.02, 0.06, 0.02, 0.06], "negative speed at zero"),
    ] {
    let params = @linear_algebra.QlArray::from_iter(values.iter())
    let result = Ok(@models.CalibratedModel::set_params(model, params)) catch {
      error => Err(error)
    }
    match result {
      Err(@base.QlError::Failure(actual)) => assert_eq(actual, message)
      _ => fail("expected zero-time fitting evaluation to fail")
    }
  }
  @models.CalibratedModel::set_params(
    model,
    @linear_algebra.QlArray::from_iter([0.03, 0.03, 0.04, 0.04].iter()),
  )
  assert_eq(model.a(), 0.03)
  assert_eq(model.sigma(), 0.04)
}

///|
test "quote changes and relinks refresh speed before dependent volatility on every first read" {
  let today = @time.Date::new(2026, 1, 15)
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let quote = @quotes.SimpleQuote::new(Some(0.02))
  let quote_handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(quote => {
    @observe.Observable::node(quote)
  })
  quote_handle.link_to(Some(quote))
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    quote_handle,
    day_counter=counter,
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let knots = [today, today.add_days(365)]
  let replacement : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.06, counter,
  )
  for
    first_read in [
      "a", "speed", "vol", "sigma", "variance", "parameter", "hw_dynamics", "tree",
      "bond_option",
    ] {
    quote.set_value(0.02)
    handle.link_to(Some(curve))
    let retained = []
    let speed_factory = hull_white_test_factory(retained, () => {
      handle.get().discount_time(1.0)
    })
    // The model becomes available to the factory callbacks after construction.
    let mut read_speed : (Double) -> Double raise = t => retained[0].call(t)
    let mut reading_speed = false
    let dependent_speed = fn() -> Double raise @base.QlError {
      @base.ql_require(
        !reading_speed,
        "volatility re-entered while reading speed",
      )
      reading_speed = true
      defer {
        reading_speed = false
      }
      @base.ql_wrap(() => read_speed(0.5))
    }
    let mut reject_fit = false
    let mut vol_updates = 0
    let dependent_factory = hull_white_test_factory(
      retained,
      () => {
        vol_updates += 1
        dependent_speed() / 0.1
      },
      validate_value=(t, value) => {
        if t == 0.0 {
          let expected = 0.02 * (dependent_speed() / 0.1)
          @base.ql_require(
            value == expected,
            "volatility fitted with stale speed",
          )
          if reject_fit {
            @base.ql_fail("volatility fit rejected")
          }
        }
      },
    )
    let vol_factory = @interpolations.InterpolationFactory::without_update_flag((
        x,
        y,
      ) => {
        let expected = 0.1 * handle.get().discount_time(1.0)
        @base.ql_require(
          retained[0].call(0.5) == expected,
          "speed interpolation must be ready when constructing volatility",
        )
        @interpolations.interpolate_without_update(dependent_factory, x, y)
      },
    )
    let model = @shortrate.GeneralizedHullWhite::with_interpolations(
      handle,
      knots,
      knots,
      [0.1, 0.1],
      [0.02, 0.02],
      speed_factory,
      vol_factory,
    )
    let speed = model.speed()
    read_speed = speed
    let vol = model.vol()
    let base = @models.CalibratedModel::calibrated_model_base(model)
    let mut speed_sample = 0.1
    let check = fn(rate) raise {
      let scale = @math.exp(-rate)
      let expected_speed = speed_sample * scale
      let expected_vol = 0.02 * (expected_speed / 0.1)
      let (actual, expected) = match first_read {
        "a" => (model.a(), expected_speed)
        "speed" => (speed(0.5), expected_speed)
        "vol" => (vol(0.5), expected_vol)
        "sigma" => (model.sigma(), expected_vol)
        "variance" => {
          let twice_speed = 2.0 * expected_speed
          let variance = expected_vol *
            expected_vol *
            -@math.expm1(-twice_speed) /
            twice_speed
          (model.variance_between(0.0, 1.0), variance)
        }
        "hw_dynamics" => {
          let process = model.hw_dynamics().process()
          (process.diffusion(0.5, 0.0), expected_vol)
        }
        "tree" => {
          let grid = @lattice.TimeGrid::new(1.0, 2)
          let tree = @rate_models.OneFactorModel::one_factor_tree(model, grid)
          let prices = @lattices.TreeLattice::state_prices(tree, 2)
          let mut price = 0.0
          for j in 0..<prices.length() {
            price += prices[j]
          }
          @testkit.assert_close_fraction(price, scale, 1.0e-8)
          (model.sigma(), expected_vol)
        }
        "bond_option" => {
          let price = model.discount_bond_option(
            @valuation.Call,
            0.95,
            0.5,
            1.0,
          )
          let benchmark = @shortrate.GeneralizedHullWhite::classical(
            handle,
            a=expected_speed,
            sigma=expected_vol,
          )
          (
            price,
            benchmark.discount_bond_option(@valuation.Call, 0.95, 0.5, 1.0),
          )
        }
        _ => (base.arguments()[1].value(0.5), expected_vol)
      }
      @testkit.assert_close_fraction(actual, expected, 1.0e-12)
      @testkit.assert_close_fraction(speed(0.5), expected_speed, 1.0e-13)
      @testkit.assert_close_fraction(vol(0.5), expected_vol, 1.0e-13)
      @testkit.assert_close_fraction(
        retained[0].call(0.5),
        expected_speed,
        1.0e-13,
      )
      @testkit.assert_close_fraction(
        retained[1].call(0.5),
        expected_vol,
        1.0e-13,
      )
    }
    check(0.02)
    quote.set_value(0.04)
    check(0.04)
    handle.link_to(Some(replacement))
    check(0.06)
    speed_sample = 0.2
    @models.CalibratedModel::set_params(
      model,
      @linear_algebra.QlArray::from_iter([0.2, 0.2, 0.02, 0.02].iter()),
    )
    check(0.06)
    if first_read == "a" {
      @models.CalibratedModel::update(model)
      reject_fit = true
      let result = Ok(model.a()) catch { error => Err(error) }
      assert_true(result is Err(@base.Failure("volatility fit rejected")))
      reject_fit = false
      let updates_before_retry = vol_updates
      check(0.06)
      assert_eq(vol_updates, updates_before_retry + 1)
      let parameter = base.arguments()[0]
      parameter.set_param(0, 0.3)
      parameter.set_param(1, 0.3)
      speed_sample = 0.3
      @testkit.assert_close_fraction(
        parameter.value(0.5),
        speed_sample * @math.exp(-0.06),
        1.0e-13,
      )
      check(0.06)
    }
  }
}

///|
test "single-knot linear-flat interpolation reports invalid interval indices" {
  let interpolation = @shortrate.LinearFlatInterpolation::new([1.0], [4.0])
  interpolation.enable_extrapolation()
  assert_eq(interpolation.primitive(0.0), -4.0)
  assert_eq(interpolation.derivative(0.0), 0.0)
  assert_eq(interpolation.derivative(1.0 - @base.QL_EPSILON), 0.0)
  assert_eq(interpolation.derivative(2.0), 0.0)
  assert_singleton_interval_error(
    () => interpolation.primitive(1.0),
    "primitive",
  )
  assert_singleton_interval_error(
    () => interpolation.primitive(2.0),
    "primitive",
  )
  assert_singleton_interval_error(
    () => interpolation.derivative(1.0),
    "derivative",
  )
  let factory = @shortrate.LinearFlat::new()
  for view in [interpolation.interpolation(), factory.interpolate([1.0], [4.0])] {
    assert_eq(view.primitive(0.0, allow_extrapolation=true), -4.0)
    assert_eq(view.derivative(2.0, allow_extrapolation=true), 0.0)
    assert_singleton_interval_error(() => view.primitive(1.0), "primitive")
    assert_singleton_interval_error(
      () => view.primitive(2.0, allow_extrapolation=true),
      "primitive",
    )
    assert_singleton_interval_error(() => view.derivative(1.0), "derivative")
    let near_right = 1.0 + @base.QL_EPSILON
    assert_true(view.is_in_range(near_right))
    assert_singleton_interval_error(
      () => view.derivative(near_right),
      "derivative",
    )
  }
  assert_singleton_interval_error(
    () => interpolation.derivative(1.0 + @base.QL_EPSILON),
    "derivative",
  )
}

///|
test "generalized Hull-White recalibrates interpolation and fits the yield curve" {
  let today = @time.Date::new(2026, 1, 15)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let end = today.add_days(365)
  let model = @shortrate.GeneralizedHullWhite::new(
    handle,
    [today, end],
    [today],
    [0.1, 0.3],
    [0.01],
    f=x => @math.ln(x),
    f_inverse=x => @math.exp(x),
  )
  let speed = model.speed()
  assert_eq(speed(0.5), 0.2)
  assert_eq(model.fixed_reversion(), [true, true, false])
  @models.CalibratedModel::set_params(
    model,
    @linear_algebra.QlArray::from_iter([0.2, 0.6, 0.02].iter()),
  )
  assert_eq(speed(0.5), 0.4)
  let analytic = model.hw_dynamics()
  @testkit.assert_close_fraction(analytic.short_rate(0.0, 0.0), 0.05, 1.0e-9)
  let grid = @lattice.TimeGrid::new(1.0, 4)
  let tree = @rate_models.OneFactorModel::one_factor_tree(model, grid)
  for i in 1..<grid.size() {
    let prices = @lattices.TreeLattice::state_prices(tree, i)
    let mut sum = 0.0
    for j in 0..<prices.length() {
      sum += prices[j]
    }
    @testkit.assert_close_fraction(sum, @math.exp(-0.05 * grid.get(i)), 1.0e-8)
  }
}

///|
test "classical Hull-White prices a bond option at zero mean reversion" {
  let today = @time.Date::new(2026, 1, 15)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.05,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(curve => @observe.Observable::node(curve))
  handle.link_to(Some(curve))
  let model = @shortrate.GeneralizedHullWhite::classical(
    handle,
    a=0.0,
    sigma=0.02,
  )
  let expected = @formulas.black_formula(
    @valuation.Call,
    0.9 * @math.exp(-0.05),
    @math.exp(-0.15),
    0.04,
  )
  @testkit.assert_close_fraction(
    model.discount_bond_option(@valuation.Call, 0.9, 1.0, 3.0),
    expected,
    1.0e-12,
  )
  let dynamics = Ok(@rate_models.OneFactorModel::dynamics(model)) catch {
    error => Err(error)
  }
  assert_true(dynamics is Err(_))
}

///|
test "direct speed edits reach dependent volatility and the fit on every first read" {
  let today = @time.Date::new(2026, 1, 15)
  let counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let quote = @quotes.SimpleQuote::new(Some(0.02))
  let quote_handle : @observe.Handle[&@quotes.Quote] = @observe.Handle::new(q => {
    @observe.Observable::node(q)
  })
  quote_handle.link_to(Some(quote))
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    quote_handle,
    day_counter=counter,
  )
  let replacement : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today, 0.06, counter,
  )
  let handle = @observe.Handle::new(c => @observe.Observable::node(c))
  let knots = [today, today.add_days(365)]
  for event in ["update", "quote", "relink", "direct"] {
    for first in ["vol", "sigma", "parameter", "variance", "a", "fit"] {
      quote.set_value(0.02)
      handle.link_to(Some(curve))
      let retained = []
      let speed_factory = hull_white_test_factory(retained, () => 1.0)
      let mut read_speed : (Double) -> Double raise = t => retained[0].call(t)
      let mut fitted_midpoint = 0.0
      let mut vol_updates = 0
      let vol_factory = hull_white_test_factory(
        retained,
        () => {
          vol_updates += 1
          @base.ql_wrap(() => read_speed(0.5))
        },
        validate_value=(t, _) => {
          if t == 0.0 {
            fitted_midpoint = @base.ql_wrap(() => read_speed(0.5))
          }
        },
      )
      let model = @shortrate.GeneralizedHullWhite::with_interpolations(
        handle,
        knots,
        knots,
        [0.1, 0.1],
        [0.02, 0.02],
        speed_factory,
        vol_factory,
      )
      read_speed = model.speed()
      let vol = model.vol()
      let params = @models.CalibratedModel::calibrated_model_base(model).arguments()
      let before = vol_updates
      params[0].set_param(1, 0.3)
      match event {
        "update" => @models.CalibratedModel::update(model)
        "quote" => quote.set_value(0.04)
        "relink" => handle.link_to(Some(replacement))
        _ => ()
      }
      match first {
        "vol" => assert_eq(vol(0.5), 0.004)
        "sigma" => assert_eq(model.sigma(), 0.004)
        "parameter" => assert_eq(params[1].value(0.5), 0.004)
        "variance" => {
          let benchmark = @shortrate.GeneralizedHullWhite::new(
            handle,
            knots,
            knots,
            [0.1, 0.3],
            [0.004, 0.004],
          )
          assert_eq(
            model.variance_between(0.0, 1.0),
            benchmark.variance_between(0.0, 1.0),
          )
        }
        "a" => assert_eq(model.a(), 0.1)
        _ => {
          let dynamics = model.hw_dynamics()
          assert_eq(dynamics.process().diffusion(0.5, 0.0), 0.004)
        }
      }
      assert_eq(fitted_midpoint, 0.2)
      assert_eq(read_speed(0.5), 0.2)
      assert_eq(vol(0.5), 0.004)
      assert_eq(retained[0].call(0.5), 0.2)
      assert_eq(retained[1].call(0.5), 0.004)
      assert_eq(vol_updates, before + 1)
    }
  }
}

///|
test "constructing volatility precedes the final speed update" {
  let today = @time.Date::new(2026, 1, 15)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(c => @observe.Observable::node(c))
  handle.link_to(Some(curve))
  let knots = [today, today.add_days(365)]
  let mut multiplier = 1.0
  let events = []
  let speed_factory = hull_white_test_factory([], () => {
    events.push("speed")
    multiplier
  })
  let vol_factory = @interpolations.InterpolationFactory::without_update_flag((
    x,
    y,
  ) => {
    multiplier = 2.0
    hull_white_test_interpolation(
      x,
      y,
      () => {
        events.push("vol")
        1.0
      },
      update=true,
    )
  })
  let model = @shortrate.GeneralizedHullWhite::with_interpolations(
    handle,
    knots,
    knots,
    [0.1, 0.1],
    [0.02, 0.02],
    speed_factory,
    vol_factory,
  )
  assert_eq(model.a(), 0.2)
  assert_eq(events, ["speed", "vol", "speed", "vol"])
}

///|
test "factories with an update flag initialize before the two fitting updates" {
  let today = @time.Date::new(2026, 1, 15)
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    today,
    0.02,
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let handle = @observe.Handle::new(c => @observe.Observable::node(c))
  handle.link_to(Some(curve))
  let knots = [today, today.add_days(365)]
  let flags = []
  let updates = []
  let factory = name => {
    @interpolations.InterpolationFactory::with_update_flag((x, y, update) => {
      flags.push(update)
      hull_white_test_interpolation(
        x,
        y,
        () => {
          updates.push(name)
          1.0
        },
        update~,
      )
    })
  }
  let _ = @shortrate.GeneralizedHullWhite::with_interpolations(
    handle,
    knots,
    knots,
    [0.1, 0.1],
    [0.02, 0.02],
    factory("speed"),
    factory("vol"),
  )
  assert_eq((flags, updates), ([true, true], ["speed", "vol", "speed", "vol"]))
}
