// Ported from QuantLib v1.44 test-suite/vpp.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011, 2012 Klaus Spanderen

///|
let vpp_test_power_prices : Array[Double] = [
  40.40, 36.71, 31.87, 25.81, 31.61, 35.00, 46.22, 60.68, 42.45, 38.01, 33.84, 29.79,
  31.84, 38.53, 49.23, 59.92, 43.85, 37.47, 34.89, 29.99, 30.85, 29.19, 29.25, 38.67,
  36.90, 25.93, 22.12, 20.19, 17.19, 19.29, 13.51, 18.14, 33.76, 30.48, 25.63, 18.01,
  23.86, 32.41, 48.56, 64.69, 38.42, 39.31, 32.73, 29.97, 31.41, 35.02, 46.85, 58.12,
  39.14, 35.42, 32.61, 28.76, 29.41, 35.83, 46.73, 61.41, 61.01, 59.43, 60.43, 66.29,
  62.79, 62.66, 57.66, 51.63, 62.18, 60.53, 61.94, 64.86, 59.57, 58.15, 53.74, 48.36,
  45.64, 51.21, 51.54, 50.79, 54.50, 49.92, 41.58, 39.81, 28.86, 37.42, 39.78, 42.36,
  45.67, 36.84, 33.91, 28.75, 62.97, 63.84, 62.91, 68.77, 64.33, 61.95, 59.12, 54.89,
  63.62, 60.90, 66.57, 69.51, 64.71, 59.89, 57.28, 57.10, 65.09, 63.82, 67.52, 70.51,
  65.59, 59.36, 58.22, 54.64, 52.17, 53.02, 57.12, 53.50, 53.16, 49.21, 52.21, 40.96,
  49.01, 47.94, 49.89, 53.83, 52.96, 50.33, 51.72, 46.99, 39.06, 47.99, 47.91, 52.35,
  48.51, 47.39, 50.45, 43.66, 25.62, 35.76, 42.76, 46.51, 45.62, 46.79, 48.76, 41.00,
  52.65, 55.57, 57.67, 56.79, 55.15, 54.74, 50.31, 47.49, 53.72, 55.62, 55.89, 58.11,
  54.46, 52.92, 49.61, 44.68, 51.59, 57.44, 56.50, 55.12, 57.22, 54.61, 49.92, 45.20,
]

///|
let vpp_test_fuel_prices : Array[Double] = [
  20.74, 21.65, 20.78, 21.58, 21.43, 20.82, 22.02, 21.52, 21.02, 21.46, 21.75, 20.69,
  22.16, 20.38, 20.82, 20.68, 20.57, 21.92, 22.04, 20.45, 20.75, 21.92, 20.53, 20.67,
  20.88, 21.02, 20.82, 21.67, 21.82, 22.12, 20.45, 20.74, 22.39, 20.95, 21.71, 20.70,
  20.94, 21.59, 22.33, 21.13, 21.50, 21.42, 20.56, 21.23, 21.37, 21.90, 20.62, 21.17,
  21.86, 22.04, 22.05, 21.00, 20.70, 21.12, 21.26, 22.40, 21.31, 22.24, 21.96, 21.02,
  21.71, 20.48, 21.36, 21.75, 21.90, 20.44, 21.26, 22.29, 20.34, 21.79, 21.66, 21.50,
  20.76, 20.27, 20.84, 20.24, 21.97, 20.52, 20.98, 21.40, 20.39, 20.71, 20.78, 20.30,
  21.56, 21.72, 20.27, 21.57, 21.82, 20.57, 21.33, 20.51, 22.32, 21.99, 20.57, 22.11,
  21.56, 22.24, 20.62, 21.70, 21.11, 21.19, 21.79, 20.46, 22.21, 20.82, 20.52, 22.29,
  20.71, 21.45, 22.40, 20.63, 20.95, 21.97, 22.20, 20.67, 21.01, 22.25, 20.76, 21.33,
  20.49, 20.33, 21.94, 20.64, 20.99, 21.09, 20.97, 22.17, 20.72, 22.06, 20.86, 21.40,
  21.75, 20.78, 21.79, 20.47, 21.19, 21.60, 20.75, 21.36, 21.61, 20.37, 21.67, 20.28,
  22.33, 21.37, 21.33, 20.87, 21.25, 22.01, 22.08, 20.81, 20.70, 21.84, 21.82, 21.68,
  21.24, 22.36, 20.83, 20.64, 21.03, 20.57, 22.34, 20.96, 21.54, 21.26, 21.43, 22.39,
]

///|
fn vpp_test_kluge_ext_ou() -> @experimental_processes.KlugeExtOUProcess raise {
  let power_ou = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
    7.0,
    1.4,
    0.0,
    _ => 0.0,
  )
  let power = @experimental_processes.ExtOUWithJumpsProcess::new(
    power_ou,
    0.0,
    200.0,
    4.0,
    1.0 / 0.2,
  )
  let gas = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
    4.45,
    (1.3 : Double).sqrt(),
    0.0,
    _ => 0.0,
  )
  @experimental_processes.KlugeExtOUProcess::new(0.7, power, gas)
}

///|
test "Swing exercise casts preserve identity and exclude other exercise types" {
  let date = @time.Date::new(2011, 12, 19)
  let morning = @options.SwingExercise::new([date], seconds=[3600])
  let evening = @options.SwingExercise::new([date], seconds=[43200])
  guard @options.as_swing_exercise(morning) is Some(first) else {
    fail("expected the morning SwingExercise")
  }
  assert_true(physical_equal(first, morning))
  assert_true(
    @options.as_swing_exercise(@valuation.EuropeanExercise::new(date)) is None,
  )
  guard @options.as_swing_exercise(evening) is Some(second) else {
    fail("expected the evening SwingExercise")
  }
  assert_true(physical_equal(second, evening))
  assert_true(
    @options.as_swing_exercise(@valuation.BermudanExercise::new([date])) is None,
  )
  guard @options.as_swing_exercise(morning) is Some(first_again) else {
    fail("expected the morning SwingExercise again")
  }
  assert_true(physical_equal(first_again, morning))
}

///|
test "VPP concrete and trait calculations use the current intraday exercise" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    let date = today.add_days(1)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let morning = @options.SwingExercise::new([date], seconds=[3600])
    let evening = @options.SwingExercise::new([date], seconds=[43200])
    let morning_time = morning.exercise_times(dc, today)[0]
    let evening_time = evening.exercise_times(dc, today)[0]
    let rate = @yield.FlatForward::with_rate(today, 0.0, dc)
    let engine = @finitedifferences.FdSimpleKlugeExtOUVPPEngine::new(
      vpp_test_kluge_ext_ou(),
      rate,
      None,
      Some([(morning_time, 0.0), (evening_time, @core_math.ln(100.0))]),
      0.0,
      x_grid=5,
      y_grid=5,
      g_grid=5,
    )
    let trait_engine : &@valuation.AbstractPricingEngine = engine
    let core = @finitedifferences.VanillaVPPOptionEngine::core(engine)
    let args = core.get_arguments()
    let payoff = @options.AverageBasketPayoff::new(
      @options.VanillaForwardPayoff::new(Call, 0.0),
      @linear_algebra.QlArray::from_iter([1.0, -2.0].iter()),
    )
    args.base_arguments_.set_payoff(Some(payoff))
    args.heatRate = Some(2.0)
    args.pMin = Some(8.0)
    args.pMax = Some(40.0)
    args.tMinUp = Some(2)
    args.tMinDown = Some(2)
    args.startUpFuel = Some(0.0)
    args.startUpFixCost = Some(0.0)

    let calculate_both = fn() raise {
      engine.calculate()
      let direct = core.get_results().instrument_results.value.unwrap()
      trait_engine.reset()
      trait_engine.calculate()
      let dispatched = core.get_results().instrument_results.value.unwrap()
      @testkit.assert_golden(dispatched, direct, atol=1.0e-12, rtol=0.0)
      direct
    }
    args.base_arguments_.set_exercise(Some(evening))
    let evening_value = calculate_both()
    args.base_arguments_.set_exercise(Some(morning))
    let morning_value = calculate_both()
    assert_true(evening_value > morning_value + 1.0)

    let option = @finitedifferences.VanillaVPPOption::new(
      2.0, 8.0, 40.0, 2, 2, 0.0, 0.0, morning,
    )
    option.setupArguments(args)
    @testkit.assert_golden(
      calculate_both(),
      morning_value,
      atol=1.0e-12,
      rtol=0.0,
    )
    args.base_arguments_.set_exercise(Some(evening))
    @testkit.assert_golden(
      calculate_both(),
      evening_value,
      atol=1.0e-12,
      rtol=0.0,
    )

    let bermudan = @valuation.BermudanExercise::new([date])
    for exercise in ([Some(bermudan), None] : Array[&@valuation.Exercise?]) {
      args.base_arguments_.set_exercise(exercise)
      let error_message = fn(calculate : () -> Unit raise) raise {
        calculate() catch {
          @base.Requirement(message) => return message
          error => raise error
        }
        fail("expected exercise requirement")
      }
      assert_eq(
        error_message(() => engine.calculate()),
        "Swing exercise supported only",
      )
      assert_eq(
        error_message(() => trait_engine.calculate()),
        "Swing exercise supported only",
      )
    }
  })
}

///|
fn vpp_test_generator(
  process : &@processes.StochasticProcess,
  grid : @lattice.TimeGrid,
  seed : UInt64,
) -> @montecarlo.MultiPathGenerator[@montecarlo.PseudoRandomRsgType] raise {
  let sequence = @randomnumbers.pseudo_random().make_sequence_generator(
    process.factors() * (grid.size() - 1),
    seed~,
  )
  @montecarlo.MultiPathGenerator::new(process, grid, sequence)
}

///|
test "vpp.cpp::testVPPIntrinsicValue" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let exercise = @options.SwingExercise::new_range(
      today,
      today.add_days(6),
      3600,
    )
    let rate = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.0,
      dc,
    )
    for
      (efficiency, expected) in [
        (0.35, 0.0),
        (0.4, 2056.04),
        (0.45, 11145.577778),
        (0.5, 26452.04),
        (0.55, 44512.461818),
        (0.6, 62000.626667),
        (0.9, 137591.911111),
      ] {
      let option = @finitedifferences.VanillaVPPOption::new(
        1.0 / efficiency,
        8.0,
        40.0,
        2,
        2,
        20.0,
        100.0,
        exercise,
      )
      option.set_pricing_engine(
        @finitedifferences.DynProgVPPIntrinsicValueEngine::new(
          vpp_test_fuel_prices, vpp_test_power_prices, 3.0, rate,
        ),
      )
      @testkit.assert_golden(option.npv(), expected, atol=1.0e-4, rtol=0.0)
    }
  })
}

///|
priv struct VppTestPathFuel {
  path : @montecarlo.Path
  shape : @finitedifferences.Shape
}

///|
priv struct VppTestPathSparkSpread {
  heat_rate : Double
  path : @montecarlo.MultiPath
  fuel : VppTestPathFuel
  power_shape : @finitedifferences.Shape
}

///|
fn vpp_test_shape_value(
  shape : @finitedifferences.Shape,
  time : Double,
) -> Double raise @base.QlError {
  let target = time - @base.QL_EPSILON.sqrt()
  @base.ql_require(target <= shape[shape.length() - 1].0, "invalid time")
  for low = 0, high = shape.length(); low < high; {
    let mid = low + (high - low) / 2
    let (knot, value) = shape[mid]
    if knot < target || (knot == target && value < 0.0) {
      continue mid + 1, high
    } else {
      continue low, mid
    }
  } nobreak {
    shape[low].1
  }
}

///|
impl @models.FdmInnerValueCalculator for VppTestPathFuel with fn innerValue(
  self,
  _,
  time,
) {
  let index = (time * 365.0 * 24.0).to_int()
  @core_math.exp(self.path[index] + vpp_test_shape_value(self.shape, time))
}

///|
impl @models.FdmInnerValueCalculator for VppTestPathFuel with fn avgInnerValue(
  self,
  iter,
  time,
) {
  @models.FdmInnerValueCalculator::innerValue(self, iter, time)
}

///|
impl @models.FdmInnerValueCalculator for VppTestPathSparkSpread with fn innerValue(
  self,
  iter,
  time,
) {
  let index = (time * 365.0 * 24.0).to_int()
  let power = @core_math.exp(
    vpp_test_shape_value(self.power_shape, time) +
    self.path[0][index] +
    self.path[1][index],
  )
  power -
  self.heat_rate *
  @models.FdmInnerValueCalculator::innerValue(self.fuel, iter, time)
}

///|
impl @models.FdmInnerValueCalculator for VppTestPathSparkSpread with fn avgInnerValue(
  self,
  iter,
  time,
) {
  @models.FdmInnerValueCalculator::innerValue(self, iter, time)
}

///|
fn vpp_test_lsm_state(
  state : @linear_algebra.QlArray,
  continuation : @linear_algebra.QlArray,
  spark_spread : Double,
  fuel_price : Double,
  args : @finitedifferences.VanillaVPPOptionArguments,
  fuel_cost_addon : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  let t_min_up = args.tMinUp.unwrap()
  let t_min_down = args.tMinDown.unwrap()
  let spread_net = spark_spread - args.heatRate.unwrap() * fuel_cost_addon
  let p_min_flow = args.pMin.unwrap() * spread_net
  let p_max_flow = args.pMax.unwrap() * spread_net
  let start_up_cost = args.startUpFixCost.unwrap() +
    (fuel_price + fuel_cost_addon) * args.startUpFuel.unwrap()
  let last = state.length() - 1
  let first_off = 2 * t_min_up
  let last_min = t_min_up - 1
  let last_max = first_off - 1
  for i in 0..<first_off {
    let flow = if i < t_min_up { p_min_flow } else { p_max_flow }
    state[i] += flow
    continuation[i] += flow
  }
  let result = @linear_algebra.QlArray::new(state.length())
  for i in 0..<last_min {
    let min_index = i + 1
    let max_index = t_min_up + min_index
    let index = if continuation[min_index] > continuation[max_index] {
      min_index
    } else {
      max_index
    }
    result[i] = state[index]
    result[t_min_up + i] = state[index]
  }
  let index = if continuation[first_off] >=
    continuation[last_min].max(continuation[last_max]) {
    first_off
  } else if continuation[last_min] >= continuation[last_max] {
    last_min
  } else {
    last_max
  }
  result[last_min] = state[index]
  result[last_max] = state[index]
  for i in 0..<(t_min_down - 1) {
    result[first_off + i] = state[first_off + i + 1]
  }
  result[last] = if continuation[last] >=
    continuation[0].max(continuation[t_min_up]) - start_up_cost {
    state[last]
  } else if continuation[0] > continuation[t_min_up] {
    state[0] - start_up_cost
  } else {
    state[t_min_up] - start_up_cost
  }
  result
}

///|
fn vpp_test_regression_value(
  coefficients : @linear_algebra.QlArray,
  basis : Array[(@linear_algebra.QlArray) -> Double raise],
  x : @linear_algebra.QlArray,
) -> Double raise {
  let mut value = 0.0
  for i, f in basis {
    value += coefficients[i] * f(x)
  }
  value
}

///|
fn vpp_test_lsm_calibrate(
  sparks : Array[VppTestPathSparkSpread],
  conditions : Array[&@finitedifferences.FdmVPPStepCondition],
  grid : @lattice.TimeGrid,
  n_states : Int32,
  basis : Array[(@linear_algebra.QlArray) -> Double raise],
  iter : @grid.FdmLinearOpIterator,
) -> Array[Array[@linear_algebra.QlArray]] raise {
  let trials = sparks.length()
  let steps = grid.size() - 1
  let prices = Array::makei(trials, _ => @linear_algebra.QlArray::new(n_states))
  let coefficients = Array::makei(steps, _ => Array(capacity=n_states))
  for i in steps>=..1 {
    let time = grid.at(i)
    let x = Array::makei(trials, j => {
      @linear_algebra.QlArray::from_iter(
        [@models.FdmInnerValueCalculator::innerValue(sparks[j], iter, time)].iter(),
      )
    })
    for state in 0..<n_states {
      let y = Array::makei(trials, j => prices[j][state])
      let fit = @linear_algebra.GeneralLinearLeastSquares::new(
        x[:],
        y[:],
        basis[:],
      ).coefficients()
      coefficients[i - 1].push(fit)
      for j in 0..<trials {
        prices[j][state] = vpp_test_regression_value(fit, basis, x[j])
      }
    }
    for j in 0..<trials {
      conditions[j].applyTo(prices[j], time)
    }
  }
  coefficients
}

///|
fn vpp_test_monte_carlo_prices(
  option : @finitedifferences.VanillaVPPOption,
  process : @experimental_processes.KlugeExtOUProcess,
  grid : @lattice.TimeGrid,
  rate : &@yield.YieldTermStructure,
  fuel_shape : @finitedifferences.Shape,
  power_shape : @finitedifferences.Shape,
  fuel_cost_addon : Double,
  fdm_price : Double,
) -> Unit raise {
  let args = @finitedifferences.VanillaVPPOptionArguments::new()
  option.setupArguments(args)
  let factory = @finitedifferences.FdmVPPStepConditionFactory::new(args)
  let mesher = @grid.FdmMesherComposite::one(factory.stateMesher())
  let mesh : @finitedifferences.FdmVPPStepConditionMesher = {
    stateDirection: 0,
    mesher,
  }
  let n_states = mesher.layout().dim()[0]
  let iter = mesher.layout().begin()
  let generator = vpp_test_generator(process, grid, 1234UL)
  let path_prices = fn(path : @montecarlo.MultiPath) {
    let fuel : VppTestPathFuel = { path: path[2], shape: fuel_shape, }
    let spark : VppTestPathSparkSpread = {
      heat_rate: args.heatRate.unwrap(),
      path,
      fuel,
      power_shape,
    }
    (fuel, spark)
  }
  let npv = @statistics.GeneralStatistics::new()
  let trials = 2500
  let steps = grid.size() - 1
  for _ in 0..<trials {
    let (fuel, spark) = path_prices(generator.next().value)
    let condition = factory.build(mesh, fuel_cost_addon, fuel, spark)
    let state = @linear_algebra.QlArray::new(n_states)
    for j in steps>=..1 {
      let time = grid.at(j)
      condition.applyTo(state, time)
      state.mul_scalar_assign(
        rate.discount_time(time) / rate.discount_time(grid.at(j - 1)),
      )
    }
    npv.add(state.back())
  }
  @testkit.assert_golden(
    npv.mean(),
    5250.0,
    atol=3.0 * npv.error_estimate(),
    rtol=0.0,
  )
  npv.reset()

  let calibration_trials = 1000
  let sparks = Array(capacity=calibration_trials)
  let conditions = Array(capacity=calibration_trials)
  for _ in 0..<calibration_trials {
    let (fuel, spark) = path_prices(generator.next().value)
    sparks.push(spark)
    conditions.push(factory.build(mesh, fuel_cost_addon, fuel, spark))
  }
  let basis = @montecarlo.LsmBasisSystem::multi_path_basis_system(
    1,
    5,
    Monomial,
  )
  let coefficients = vpp_test_lsm_calibrate(
    sparks, conditions, grid, n_states, basis, iter,
  )
  let mut pair_value = 0.0
  for i in 0..<trials {
    let (fuel, spark) = path_prices(
      if i % 2 == 0 {
        generator.next().value
      } else {
        generator.antithetic().value
      },
    )
    let x = @linear_algebra.QlArray::new(1)
    let mut state = @linear_algebra.QlArray::new(n_states)
    let continuation = @linear_algebra.QlArray::new(n_states)
    for j in steps>=..1 {
      let time = grid.at(j)
      let fuel_price = @models.FdmInnerValueCalculator::innerValue(
        fuel, iter, time,
      )
      let spread = @models.FdmInnerValueCalculator::innerValue(
        spark, iter, time,
      )
      x[0] = spread
      for k in 0..<n_states {
        continuation[k] = vpp_test_regression_value(
          coefficients[j - 1][k],
          basis,
          x,
        )
      }
      state = vpp_test_lsm_state(
        state, continuation, spread, fuel_price, args, fuel_cost_addon,
      )
    }
    pair_value += 0.5 * state.back()
    if i % 2 != 0 {
      npv.add(pair_value)
      pair_value = 0.0
    }
  }
  @testkit.assert_golden(
    npv.mean(),
    fdm_price,
    atol=3.0 * npv.error_estimate(),
    rtol=0.0,
  )
}

///|
test "vpp.cpp::testVPPPricing" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let exercise = @options.SwingExercise::new_range(
      today,
      today.add_days(6),
      3600,
    )
    let option = @finitedifferences.VanillaVPPOption::new(
      2.5, 8.0, 40.0, 6, 2, 20.0, 100.0, exercise,
    )
    let process = vpp_test_kluge_ext_ou()
    let power = process.get_kluge_process()
    let power_ou = power.get_extended_ornstein_uhlenbeck_process()
    let gas = process.get_ext_ou_process()
    let beta = power.beta()
    let eta = power.eta()
    let intensity = power.jump_intensity()
    let alpha = power_ou.speed()
    let kappa = gas.speed()
    let gas_vol = gas.volatility()
    let power_vol = power_ou.volatility()
    let fuel_cost_addon = 3.0
    let rate = @yield.FlatForward::with_rate(today, 0.0, dc)
    let n_hours = vpp_test_power_prices.length()
    let fuel_shape = Array::makei(n_hours, i => {
      let time = (i + 1).to_double() / (365.0 * 24.0)
      let shape = @core_math.ln(vpp_test_fuel_prices[i]) -
        gas_vol *
        gas_vol /
        (4.0 * kappa) *
        (1.0 - @core_math.exp(-2.0 * kappa * time))
      (time, shape)
    })
    let power_shape = Array::makei(n_hours, i => {
      let time = (i + 1).to_double() / (365.0 * 24.0)
      let shape = @core_math.ln(vpp_test_power_prices[i]) -
        power_vol *
        power_vol /
        (4.0 * alpha) *
        (1.0 - @core_math.exp(-2.0 * alpha * time)) -
        intensity /
        beta *
        @core_math.ln((eta - @core_math.exp(-beta * time)) / (eta - 1.0))
      (time, shape)
    })

    let intrinsic_rate = @yield.FlatForward::with_settlement_days_rate(
      0,
      @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
      0.0,
      dc,
    )
    option.set_pricing_engine(
      @finitedifferences.DynProgVPPIntrinsicValueEngine::new(
        vpp_test_fuel_prices, vpp_test_power_prices, fuel_cost_addon, intrinsic_rate,
      ),
    )
    @testkit.assert_golden(option.npv(), 2056.04, atol=0.1, rtol=0.0)

    option.set_pricing_engine(
      @finitedifferences.FdSimpleKlugeExtOUVPPEngine::new(
        process,
        rate,
        Some(fuel_shape),
        Some(power_shape),
        fuel_cost_addon,
        t_grid=1,
        x_grid=25,
        y_grid=11,
        g_grid=10,
      ),
    )
    let fdm_price = option.npv()
    @testkit.assert_golden(fdm_price, 5217.68, atol=0.1, rtol=0.0)
    let expiry = @valuation.Exercise::last_date(exercise)
    let grid = @lattice.TimeGrid::new(
      dc.year_fraction(today, expiry.add_days(1)),
      @valuation.Exercise::dates(exercise).length(),
    )
    vpp_test_monte_carlo_prices(
      option, process, grid, rate, fuel_shape, power_shape, fuel_cost_addon, fdm_price,
    )
  })
}

///|
test "vpp.cpp::testGemanRoncoroniProcess" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let rate : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.03, dc,
    )
    let power = @experimental_processes.GemanRoncoroniProcess::new(
      3.3, 3.1, 0.05, -0.09, 0.07, -0.40, -0.40, 1.6, 1.0, 0.5, 10.0, -7.0, -0.3,
      35.0, 9.0, 0.10, 1.9,
    )
    let gas = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      5.0,
      (1.4 : Double).sqrt(),
      1.1,
      time => 1.0 + 0.08 * time,
      discretization=Trapezodial,
    )
    let correlation = @linear_algebra.Matrix::from_rows([
      [1.0, 0.25],
      [0.25, 1.0],
    ])
    let process = @multi.StochasticProcessArray::new([power, gas], correlation)
    let horizon = 10.0
    let steps_per_year = 250
    let steps = (horizon * steps_per_year.to_double()).to_int()
    let grid = @lattice.TimeGrid::new(horizon, steps)
    let generator = vpp_test_generator(process, grid, 421UL)
    let npv = @statistics.GeneralStatistics::new()
    let on_time = @statistics.GeneralStatistics::new()
    let trials = 250
    for _ in 0..<trials {
      let path = generator.next().value
      let mut plant_value = 0.0
      for i in 1..<=steps {
        let time = i.to_double() / steps_per_year.to_double()
        let discount = rate.discount_time(time)
        let fuel_price = @core_math.exp(path[1][i])
        let electricity_price = @core_math.exp(path[0][i])
        let spread = electricity_price - 8.0 * fuel_price
        plant_value += spread.max(0.0) * discount
        on_time.add(if spread > 0.0 { 1.0 } else { 0.0 })
      }
      npv.add(plant_value)
    }
    @testkit.assert_golden(
      npv.mean(),
      12500.0,
      atol=3.0 * npv.error_estimate(),
      rtol=0.0,
    )
    let calculated = on_time.mean()
    let error = (calculated * (1.0 - calculated)).sqrt() / trials.to_double()
    @testkit.assert_golden(calculated, 0.43, atol=3.0 * error, rtol=0.0)
  })
}

///|
test "vpp.cpp::testSimpleExtOUStorageEngine" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let maturity = @time.Date::new(2012, 12, 18)
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let dates = []
    for date = today.add_days(1); date <= maturity; date = date.add_days(1) {
      dates.push(date)
    }
    let exercise = @valuation.BermudanExercise::new(dates[:])
    let process = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      1.0,
      0.5,
      3.0,
      _ => 3.0,
    )
    let rate = @yield.FlatForward::with_rate(today, 0.1, dc)
    let engine = @finitedifferences.FdSimpleExtOUStorageEngine::new(
      process,
      rate,
      t_grid=1,
      x_grid=25,
    )
    let option = @options.VanillaStorageOption::new(exercise, 50.0, 0.0, 1.0)
    option.set_pricing_engine(engine)
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      69.5755,
      atol=5.0e-2,
      rtol=0.0,
    )
  })
}

///|
test "vpp.cpp::testKlugeExtOUSpreadOption" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let expiry = @time.Date::new(2012, 12, 18)
    let maturity = dc.year_fraction(today, expiry)
    let power_ou = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      1.0,
      2.0,
      3.0,
      _ => 3.0,
    )
    let power = @experimental_processes.ExtOUWithJumpsProcess::new(
      power_ou, 0.0, 5.0, 1.0, 2.0,
    )
    let gas = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      1.0,
      (1.4 : Double).sqrt(),
      3.0,
      _ => 3.0,
      discretization=Trapezodial,
    )
    let process = @experimental_processes.KlugeExtOUProcess::new(
      0.5, power, gas,
    )
    let rate = @yield.FlatForward::with_rate(today, 0.0, dc)
    let payoff = @options.AverageBasketPayoff::new(
      @instruments.PlainVanillaPayoff::new(Call, 0.0),
      @linear_algebra.QlArray::from_iter([1.0, -2.0].iter()),
    )
    let option = @options.BasketOption::new(
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    option.set_pricing_engine(
      @finitedifferences.FdKlugeExtOUSpreadEngine::new(
        process,
        rate,
        t_grid=5,
        x_grid=200,
        y_grid=50,
        u_grid=20,
      ),
    )
    let grid = @lattice.TimeGrid::new(maturity, 50)
    let generator = vpp_test_generator(process, grid, 1234UL)
    let npv = @statistics.GeneralStatistics::new()
    for _ in 0..<20000 {
      let path = generator.next().value
      let prices = @linear_algebra.QlArray::from_iter(
        [
          @core_math.exp(path[0].back() + path[1].back()),
          @core_math.exp(path[2].back()),
        ].iter(),
      )
      npv.add(@options.BasketPayoff::evaluate_basket(payoff, prices))
    }
    @testkit.assert_golden(
      @valuation.Instrument::npv(option),
      npv.mean(),
      atol=3.0 * npv.error_estimate(),
      rtol=0.0,
    )
  })
}

///|
test "vpp.cpp::testKlugeExtOUMatrixDecomposition" {
  @testkit.with_saved_settings(fn() raise {
    let today = @time.Date::new(2011, 12, 18)
    @observe.Settings::set(evaluation_date=Some(today))
    let process = vpp_test_kluge_ext_ou()
    let power = process.get_kluge_process()
    let maturity = 1.0
    let mesher = @grid.FdmMesherComposite::three(
      @grid.FdmSimpleProcess1dMesher::new(
        50,
        power.get_extended_ornstein_uhlenbeck_process(),
        maturity,
      ),
      @grid.ExponentialJump1dMesher::new(
        20,
        power.beta(),
        power.jump_intensity(),
        power.eta(),
      ),
      @grid.FdmSimpleProcess1dMesher::new(
        20,
        process.get_ext_ou_process(),
        maturity,
      ),
    )
    let dc = @daycounters.ActualActual::new(ISDA).to_day_counter()
    let rate = @yield.FlatForward::with_rate(today, 0.0, dc)
    let op = @finitedifferences.FdmKlugeExtOUOp::new(
      mesher,
      process,
      rate,
      [],
      16,
    )
    op.set_time(0.1, 0.2)
    let x = @linear_algebra.QlArray::new(mesher.layout().size())
    let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=12345UL)
    for i in 0..<x.length() {
      x[i] = rng.nextReal()
    }
    let tolerance = 1.0e-9
    let expected = op.apply(x)
    let expected_mixed = op.apply_mixed(x)
    let decomposition = op.to_matrix_decomp()
    let calculated = @linear_algebra.prod(@grid.FdmLinearOp::to_matrix(op), x)
    let calculated_mixed = @linear_algebra.prod(decomposition[3], x)
    for i in 0..<x.length() {
      let bound = tolerance.max(expected[i].abs() * tolerance)
      @testkit.assert_golden(calculated[i], expected[i], atol=bound, rtol=0.0)
      @testkit.assert_golden(
        calculated_mixed[i],
        expected_mixed[i],
        atol=bound,
        rtol=0.0,
      )
    }
    for direction in 0..<3 {
      let expected = op.apply_direction(direction, x)
      let calculated = @linear_algebra.prod(decomposition[direction], x)
      for i in 0..<x.length() {
        @testkit.assert_golden(
          calculated[i],
          expected[i],
          atol=tolerance.max((expected[i] * tolerance).abs()),
          rtol=0.0,
        )
      }
    }
  })
}
