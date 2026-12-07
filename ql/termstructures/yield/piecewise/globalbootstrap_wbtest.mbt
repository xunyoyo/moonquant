///|
priv struct TwoTrialOptimizer {
  residuals : Array[Array[Double]]
}

///|
impl @optimization.OptimizationMethod for TwoTrialOptimizer with fn minimize(
  self,
  problem,
  _,
) raise {
  for trial in [[0.75, 0.5], [0.25, 0.875]] {
    let residual = problem.values(
      @linear_algebra.QlArray::from_iter(trial.iter()),
    )
    self.residuals.push(residual.iter().collect())
  }
  @optimization.StationaryPoint
}

///|
test "joint trials update observer caches before helpers query the other curve" {
  let today = @time.Date::new(2023, 1, 1)
  let pillar = @time.Date::new(2024, 1, 1)
  let optimizer = TwoTrialOptimizer::{ residuals: [], }
  let parent = MultiCurveBootstrap::new(optimizer~)
  let observer = @observe.Node::new()
  let relay = @observe.Node::new()
  relay.register_with(observer)
  let curves = Array::makei(2, _ => bootstrap_test_curve(today, []))
  let bootstraps = Array::makei(2, _ => GlobalBootstrap::new())
  let mut reentries = 0
  let caches = Array::makei(2, i => {
    let other = curves[1 - i]
    let price = @observe.LazyObject::new(fn() raise {
      other.lazy_base.calculate(fn() raise {
        reentries += 1
        @base.ql_fail("cross-curve query reentered bootstrap")
      })
      other.value_at(pillar)
    })
    @observe.Observable::node(price).register_with(relay)
    let helper = bootstrap_test_helper(
      pillar,
      pillar,
      @quotes.Value(1.0),
      curves[i],
    )
    curves[i].instruments_.push(BootstrapTestHelper::{
      base: helper.base(),
      price: () => try! price.get(),
    })
    price
  })
  let revision = @observe.current_revision()
  parent.add_observer(observer)
  parent.add(bootstraps[0])
  parent.add_observer(observer)
  parent.add(bootstraps[1])
  assert_eq(@observe.current_revision(), revision)
  for i in 0..<2 {
    bootstraps[i].setup(curves[i])
  }
  let before = curves.map(c => c.term_base.node.verify())
  let before_trials = observer.verify()
  bootstraps[0].calculate()
  assert_eq(optimizer.residuals, [[0.5, 0.25], [0.125, 0.75]])
  assert_eq(reentries, 0)
  assert_eq(parent.observers.length(), 2)
  assert_true(observer.verify() > before_trials)
  assert_eq(relay.verify(), observer.verify())
  for i in 0..<2 {
    assert_eq(caches[i].calculation_count(), 2UL)
    assert_eq(curves[i].term_base.node.verify(), before[i])
    assert_true(curves[i].lazy_base.is_calculated())
    assert_true(bootstraps[i].valid_curve)
  }
}

///|
priv struct CountedLinear {
  linear : @interpolations.Interpolation
  updated : () -> Unit
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn update(self) raise {
  (self.updated)()
  self.linear.update()
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn value(self, x) raise {
  self.linear.call(x)
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn x_min(self) {
  try! self.linear.x_min()
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn x_max(self) {
  try! self.linear.x_max()
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn x_values(self) {
  try! self.linear.x_values()
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn y_values(self) {
  try! self.linear.y_values()
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn is_in_range(
  self,
  x,
) {
  try! self.linear.is_in_range(x)
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn primitive(
  self,
  x,
) raise {
  self.linear.primitive(x)
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn derivative(
  self,
  x,
) raise {
  self.linear.derivative(x)
}

///|
impl @interpolations.InterpolationImpl for CountedLinear with fn second_derivative(
  self,
  x,
) raise {
  self.linear.second_derivative(x)
}

///|
#derive(Eq)
priv enum GuessSource {
  Custom
  Global
  Pointwise
}

///|
test "moving curve initial guesses preserve calibrated interpolation and update order" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2023, 1, 1)
    let first = @time.Date::new(2024, 1, 1)
    let second = @time.Date::new(2025, 1, 1)
    for
      (source, joint) in [
        (Custom, false),
        (Global, false),
        (Pointwise, false),
        (Custom, true),
        (Global, true),
        (Pointwise, true),
      ] {
      @observe.Settings::set(evaluation_date=Some(today))
      let mut builds = 0
      let mut updates = 0
      let factory = @interpolations.InterpolationFactory::with_update_flag((
        x,
        y,
        update,
      ) => {
        builds += 1
        let counted = CountedLinear::{
          linear: @interpolations.Linear::interpolate(x, y, update=false),
          updated: () => updates += 1,
        }
        let result = @interpolations.Interpolation::new(
          implementation=Some(counted),
        )
        if update {
          result.update()
        }
        result
      })
      let curve = bootstrap_test_curve(
        today,
        [(second, second, 0.9)],
        moving=true,
        interpolator=factory,
      )
      let quote = @quotes.SimpleQuote::new(Some(0.96))
      curve.instruments_.push(
        bootstrap_test_helper(
          first,
          first,
          @quotes.ExistingHandle(@quotes.quote_handle(quote)),
          curve,
        ),
      )
      let samples : Array[(Bool, Int32, Double)] = []
      fn sample(valid : Bool) -> Unit {
        samples.push((valid, updates, try! curve.interpolation_.call(0.5)))
      }
      let bootstrap = match source {
        Custom =>
          GlobalBootstrap::new(initial_guess_fn=(times, data) => {
            sample(!data.is_empty())
            if data.is_empty() {
              Array::make(times.length() - 1, 1.0)
            } else {
              data[1:].to_owned()
            }
          })
        Global => {
          curve.global_guess_fn = Some(valid => {
            sample(valid)
            (curve.data_[1:].to_owned(), valid)
          })
          GlobalBootstrap::new()
        }
        Pointwise => {
          curve.traits_.guess_fn = Some((i, c, valid) => {
            sample(valid)
            c.data()[i]
          })
          GlobalBootstrap::new()
        }
      }
      bootstrap.setup(curve)
      if joint {
        let parent = MultiCurveBootstrap::with_accuracy(curve.accuracy_)
        let other = GlobalBootstrap::new()
        other.setup(bootstrap_test_curve(today, [(second, second, 0.875)]))
        parent.add(other)
        parent.add(bootstrap)
      }
      bootstrap.calculate()
      let calls = if source == Pointwise { 2 } else { 1 }
      let expected_updates = if source == Pointwise { 1 } else { 0 }
      assert_eq(samples, Array::make(calls, (false, expected_updates, 1.0)))
      assert_eq(builds, 1)
      let first_transforms = if source == Global { 0 } else { 2 }
      assert_eq(curve.inverse_calls, first_transforms)
      let calibrated = curve.interpolation_
      let after_fit = updates
      samples.clear()
      quote.set_value(0.94)
      assert_false(curve.lazy_base.is_calculated())
      bootstrap.calculate()
      assert_eq(builds, 1)
      assert_true(physical_equal(calibrated, curve.interpolation_))
      assert_eq(samples.length(), calls)
      assert_eq(curve.inverse_calls, first_transforms + 2)
      for (valid, count, value) in samples {
        assert_true(valid)
        assert_eq(count, after_fit)
        assert_true((value - 0.98).abs() <= curve.accuracy_)
      }
      assert_true((curve.value_at(first) - 0.94).abs() <= curve.accuracy_)

      // Same number of pillars, new times: subsequent trials use the new grid.
      @observe.Settings::set(evaluation_date=Some(@time.Date::new(2023, 2, 1)))
      bootstrap.calculate()
      assert_eq(builds, 1)
      assert_eq(curve.interpolation_.x_values(), curve.times_)
      assert_true((curve.value_at(first) - 0.94).abs() <= curve.accuracy_)

      // An expired pillar forces fresh data and a cold interpolation.
      samples.clear()
      let before_expiry = updates
      @observe.Settings::set(evaluation_date=Some(first))
      bootstrap.calculate()
      assert_eq(builds, 2)
      assert_eq(samples, [(false, before_expiry + expected_updates, 1.0)])
      assert_true((curve.value_at(second) - 0.9).abs() <= curve.accuracy_)
    }
  })
}

///|
priv suberror BootstrapPenaltyError {
  Unavailable
}

///|
test "single and joint optimizers propagate the penalty callback error" {
  let today = @time.Date::new(2023, 1, 1)
  let pillar = @time.Date::new(2024, 1, 1)
  for joint in [false, true] {
    let curve = bootstrap_test_curve(today, [(pillar, pillar, 0.96)])
    let bootstrap = GlobalBootstrap::with_additional_fixed_penalties(
      [],
      () => [],
      () => raise BootstrapPenaltyError::Unavailable,
    )
    bootstrap.setup(curve)
    if joint {
      MultiCurveBootstrap::new().add(bootstrap)
    }
    let outcome = Ok(bootstrap.calculate()) catch { error => Err(error) }
    assert_true(outcome is Err(BootstrapPenaltyError::Unavailable))
  }
}
