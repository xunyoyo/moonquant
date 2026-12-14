// Ported from QuantLib v1.44 test-suite/swingoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010, 2011 Klaus Spanderen

///|
fn swingoption_kluge_process() -> @experimental_processes.ExtOUWithJumpsProcess raise @base.QlError {
  let ou = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
    1.0,
    2.0,
    3.0,
    _ => 3.0,
  )
  @experimental_processes.ExtOUWithJumpsProcess::new(ou, 0.0, 5.0, 1.0, 2.0)
}

///|
test "swingoption.cpp::testExtendedOrnsteinUhlenbeckProcess" {
  let speed = 2.5
  let volatility = 0.70
  let level = 1.43
  let schemes = [
    @experimental_processes.MidPoint,
    @experimental_processes.Trapezodial,
  ]
  let levels : Array[(Double) -> Double raise] = [
    _ => level,
    x => x + 1.0,
    x => @core_math.sin(x),
  ]
  let steps = 10000
  let dt = 10.0 / steps.to_double()
  for f in levels {
    let reference = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      speed,
      volatility,
      0.0,
      f,
      discretization=@experimental_processes.GaussLobatto,
      integration_accuracy=1.0e-6,
    )
    for scheme in schemes {
      let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=1234UL)
      let tested = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
        speed,
        volatility,
        0.0,
        f,
        discretization=scheme,
      )
      let mut time = 0.0
      let mut tested_value = 0.0
      let mut reference_value = 0.0
      for _ in 0..<steps {
        let dw = @distributions.InverseCumulativeNormal::standard_value(
          rng.nextReal(),
        )
        tested_value = @processes.StochasticProcess1D::evolve(
          tested, time, tested_value, dt, dw,
        )
        reference_value = @processes.StochasticProcess1D::evolve(
          reference, time, reference_value, dt, dw,
        )
        assert_true((tested_value - reference_value).abs() <= 1.0e-6)
        time += dt
      }
    }
  }
}

///|
fn swingoption_lower_bound(path : Array[Double], x : Double) -> Int32 {
  let mut lower = 0
  let mut upper = path.length()
  while lower < upper {
    let middle = lower + (upper - lower) / 2
    if path[middle] < x {
      lower = middle + 1
    } else {
      upper = middle
    }
  }
  lower
}

///|
test "swingoption.cpp::testFdmExponentialJump1dMesher" {
  let beta = 100.0
  let eta = 1.0 / 0.4
  let jump_intensity = 4.0
  let mesher = @grid.ExponentialJump1dMesher::new(2, beta, jump_intensity, eta)
  let ou = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
    1.0,
    1.0,
    1.0,
    _ => 1.0,
  )
  let process = @experimental_processes.ExtOUWithJumpsProcess::new(
    ou, 1.0, beta, jump_intensity, eta,
  )
  let mut x = @processes.StochasticProcess::initial_values(process)
  let dt = 1.0 / (10.0 * beta)
  let count = 1000000
  let path = Array::make(count, 0.0)
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=123UL)
  let dw = @linear_algebra.QlArray::new(3)
  for i in 0..<count {
    for factor in 0..<3 {
      dw[factor] = @distributions.InverseCumulativeNormal::standard_value(
        rng.nextReal(),
      )
    }
    x = @processes.StochasticProcess::evolve(process, 0.0, x, dt, dw)
    path[i] = x[1]
  }
  path.sort()
  let mut x_value = 1.0e-12
  while x_value < 1.0 {
    let distribution = mesher.jump_size_distribution(x_value)
    let empirical = swingoption_lower_bound(path, x_value).to_double() /
      count.to_double()
    assert_true(
      (empirical - distribution).abs() < 2.0e-3 ||
      (distribution < 0.9 && (empirical - distribution).abs() < 2.0e-2),
    )
    x_value *= 10.0
  }
}

///|
/// Draw the same three Gaussian factors per time step as MultiPathGenerator.
/// Retain only the spot values needed by the payoff.
fn swingoption_sample_spots(
  process : @experimental_processes.ExtOUWithJumpsProcess,
  grid : @lattice.TimeGrid,
  indices : Array[Int32],
  spots : Array[Double],
  rng : @randomnumbers.MersenneTwisterUniformRng,
  dw : @linear_algebra.QlArray,
) -> Unit raise {
  let mut state = @processes.StochasticProcess::initial_values(process)
  let mut next = 0
  for i in 1..<grid.size() {
    for factor in 0..<dw.length() {
      dw[factor] = @distributions.InverseCumulativeNormal::standard_value(
        rng.nextReal(),
      )
    }
    state = @processes.StochasticProcess::evolve(
      process,
      grid[i - 1],
      state,
      grid.dt(i - 1),
      dw,
    )
    if i == indices[next] {
      spots[next] = @core_math.exp(state[0] + state[1])
      next += 1
      if next == indices.length() {
        break
      }
    }
  }
}

///|
test "swingoption.cpp::testExtOUJumpVanillaEngine" {
  @observe.with_saved_settings(fn() raise {
    let process = swingoption_kluge_process()
    let today = @time.Date::new(2019, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let maturity_date = today.add_period(@time.Period::new(12, @time.Months))
    let maturity = @time.DayCounter::year_fraction(
      day_counter, today, maturity_date,
    )
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.1, day_counter,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 30.0)
    let exercise = @valuation.EuropeanExercise::new(maturity_date)
    let option = @options.VanillaOption::new(payoff, exercise)
    let engine = FdExtOUJumpVanillaEngine::new(
      process,
      curve,
      t_grid=25,
      x_grid=200,
      y_grid=50,
    )
    option.set_pricing_engine(engine)
    let fd_value = @valuation.Instrument::npv(option)

    let steps = 100
    let time_grid = @lattice.TimeGrid::new(maturity, steps)
    let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=421UL)
    let dw = @linear_algebra.QlArray::new(
      @processes.StochasticProcess::factors(process),
    )
    let statistics = @statistics.GeneralStatistics::new()
    let indices = [steps]
    let spots = [0.0]
    let discount = @yield.YieldTermStructure::discount_time(curve, maturity)
    for _ in 0..<200000 {
      swingoption_sample_spots(process, time_grid, indices, spots, rng, dw)
      statistics.add(@valuation.Payoff::evaluate(payoff, spots[0]) * discount)
    }
    let mc_value = statistics.mean()
    let mc_error = statistics.error_estimate()
    assert_true(
      (fd_value - mc_value).abs() <= 3.0 * mc_error,
      msg="FD " +
        fd_value.to_string() +
        ", MC " +
        mc_value.to_string() +
        ", error " +
        mc_error.to_string(),
    )
  })
}

///|
test "swingoption.cpp::testExtOUJumpSwingOption" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let exercise_dates = []
    let mut date = today.add_period(@time.Period::new(1, @time.Months))
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    while date < maturity {
      exercise_dates.push(date)
      date = date.add_period(@time.Period::new(1, @time.Months))
    }
    exercise_dates.push(maturity)
    let swing_exercise = @options.SwingExercise::new(exercise_dates)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 30.0)
    let forward = @options.VanillaForwardPayoff::new(@valuation.Put, 30.0)
    let process = swingoption_kluge_process()
    let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.1, day_counter,
    )
    let swing_engine = FdSimpleExtOUJumpSwingEngine::new(
      process,
      curve,
      t_grid=25,
      x_grid=50,
      y_grid=25,
    )
    let vanilla_engine = FdExtOUJumpVanillaEngine::new(
      process,
      curve,
      t_grid=25,
      x_grid=50,
      y_grid=25,
    )
    let bermudan = @options.VanillaOption::new(payoff, swing_exercise)
    bermudan.set_pricing_engine(vanilla_engine)
    let bermudan_price = @valuation.Instrument::npv(bermudan)
    let exercise_times = swing_exercise.exercise_times(day_counter, today)
    let grid = @lattice.TimeGrid::from_iter_with_steps(
      exercise_times.iter(),
      60,
    )
    let indices = exercise_times.map(time => grid.closest_index(time))
    let discounts = []
    let european_prices = []
    for date in exercise_dates {
      discounts.push(@yield.YieldTermStructure::discount(curve, date))
      let european = @options.VanillaOption::new(
        payoff,
        @valuation.EuropeanExercise::new(date),
      )
      european.set_pricing_engine(vanilla_engine)
      european_prices.push(@valuation.Instrument::npv(european))
    }
    let rng = @randomnumbers.MersenneTwisterUniformRng::new(seed=421UL)
    let dw = @linear_algebra.QlArray::new(
      @processes.StochasticProcess::factors(process),
    )
    let spots = Array::make(indices.length(), 0.0)
    let cashflows = Array::make(exercise_dates.length(), 0.0)
    for i in 0..<exercise_dates.length() {
      let rights = i + 1
      let option = @options.VanillaSwingOption::new(
        forward, swing_exercise, 0, rights,
      )
      option.set_pricing_engine(swing_engine)
      let swing_price = @valuation.Instrument::npv(option)
      let upper_bound = rights.to_double() * bermudan_price
      assert_true(swing_price - upper_bound <= 2.0e-2)

      let mut lower_bound = 0.0
      for j in (exercise_dates.length() - i - 1)..<exercise_dates.length() {
        lower_bound += european_prices[j]
      }
      assert_true(lower_bound - swing_price <= 2.0e-2)

      let statistics = @statistics.GeneralStatistics::new()
      for _ in 0..<16000 {
        swingoption_sample_spots(process, grid, indices, spots, rng, dw)
        for k, spot in spots {
          cashflows[k] = @valuation.Payoff::evaluate(payoff, spot) *
            discounts[k]
        }
        cashflows.sort_by((left, right) => right.compare(left))
        let mut best_cashflows = 0.0
        for k in 0..<rights {
          best_cashflows += cashflows[k]
        }
        statistics.add(best_cashflows)
      }
      let mc_upper_bound = statistics.mean()
      let mc_error = statistics.error_estimate()
      assert_true(swing_price - mc_upper_bound <= 2.36 * mc_error)
    }
  })
}

///|
test "swingoption.cpp::testFdBSSwingOption" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let spot = @quotes.SimpleQuote::new(Some(30.0))
    let dividend_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.02, day_counter,
    )
    let risk_free_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.14, day_counter,
    )
    let vol_curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::new(
      today,
      @time.Calendar::new(),
      0.4,
      day_counter,
    )
    let q_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    q_handle.link_to(Some(dividend_curve))
    let r_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    r_handle.link_to(Some(risk_free_curve))
    let v_handle = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    })
    v_handle.link_to(Some(vol_curve))
    let process = @equity.GeneralizedBlackScholesProcess::new(
      @quotes.quote_handle(spot),
      q_handle,
      r_handle,
      v_handle,
    )
    let maturity = today.add_period(@time.Period::new(12, @time.Months))
    let dates = []
    let mut date = today.add_period(@time.Period::new(1, @time.Months))
    while date < maturity {
      dates.push(date)
      date = date.add_period(@time.Period::new(1, @time.Months))
    }
    dates.push(maturity)
    let exercise = @options.SwingExercise::new(dates)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Put, 30.0)
    let forward = @options.VanillaForwardPayoff::new(@valuation.Put, 30.0)
    let vanilla = @options.VanillaOption::new(
      payoff,
      @options.SwingExercise::new(dates),
    )
    vanilla.set_pricing_engine(
      @vanilla_pde_lattice.FdBlackScholesVanillaEngine::new(
        process,
        t_grid=50,
        x_grid=200,
      ),
    )
    let vanilla_price = @valuation.Instrument::npv(vanilla)
    let engine = @vanilla_pde_lattice.FdSimpleBSSwingEngine::new(
      process,
      t_grid=50,
      x_grid=200,
    )
    let european_engine = @vanilla_analytic.AnalyticEuropeanEngine::new(process)
    for i in 0..<dates.length() {
      let rights = i + 1
      let option = @options.VanillaSwingOption::new(
        forward, exercise, 0, rights,
      )
      option.set_pricing_engine(engine)
      let swing_price = @valuation.Instrument::npv(option)
      let upper_bound = rights.to_double() * vanilla_price
      assert_true(swing_price - upper_bound <= 0.01)

      let mut lower_bound = 0.0
      for j in (dates.length() - i - 1)..<dates.length() {
        let european = @options.VanillaOption::new(
          payoff,
          @valuation.EuropeanExercise::new(dates[j]),
        )
        european.set_pricing_engine(european_engine)
        lower_bound += @valuation.Instrument::npv(european)
      }
      assert_true(lower_bound - swing_price <= 4.0e-2)
    }
  })
}

///|
test "swingoption.cpp::testKlugeChFVanillaPricing" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2019, 11, 22)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let expiry = today.add_period(@time.Period::new(6, @time.Months))
    let t = @time.DayCounter::year_fraction(dc, today, expiry)
    let forward = 30.0
    let strike = forward
    let beta = 5.0
    let eta = 5.0
    let intensity = 4.0
    let alpha = 4.0
    let sigma = 1.0
    let ou = @experimental_processes.ExtendedOrnsteinUhlenbeckProcess::new(
      alpha,
      sigma,
      0.0,
      _ => 0.0,
    )
    let process = @experimental_processes.ExtOUWithJumpsProcess::new(
      ou, 0.0, beta, intensity, eta,
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, strike)
    let option = @options.VanillaOption::new(
      payoff,
      @valuation.EuropeanExercise::new(expiry),
    )
    let curve = @yield.FlatForward::with_rate(today, 0.0, dc)
    let decay_x = 1.0 - @core_math.exp(-2.0 * alpha * t)
    let decay_y = 1.0 - @core_math.exp(-2.0 * beta * t)
    let shift = @core_math.ln(forward) -
      sigma * sigma / (4.0 * alpha) * decay_x -
      intensity /
      beta *
      @core_math.ln((eta - @core_math.exp(-beta * t)) / (eta - 1.0))
    let shape = [(t, shift)]
    let extrapolation = @solvers1d.RichardsonExtrapolation::new(
      fn(scale) raise {
        let engine = @finitedifferences.FdExtOUJumpVanillaEngine::new(
          process,
          curve,
          t_grid=(100.0 / scale).to_int(),
          x_grid=(200.0 / scale).to_int(),
          y_grid=(100.0 / scale).to_int(),
          shape~,
        )
        option.set_pricing_engine(engine)
        @valuation.Instrument::npv(option)
      },
      4.0,
    )
    let expected = extrapolation.evaluate_unknown_order(2.0, 1.5)
    let std_dev = ((
      2.0 * decay_y * intensity / (beta * eta * eta) +
      decay_x * sigma * sigma / alpha
    ) /
    2.0).sqrt()
    let black = @formulas.black_formula(
      @valuation.Call,
      strike,
      forward,
      std_dev,
    )
    let g1 = (2.0 - 2.0 * @core_math.exp(-3.0 * beta * t)) *
      intensity /
      (beta * eta * eta * eta) /
      (std_dev * std_dev * std_dev)
    let alpha_exp = @core_math.exp(2.0 * alpha * t)
    let beta_exp = @core_math.exp(2.0 * beta * t)
    let variance_term = 2.0 * alpha * alpha_exp * (beta_exp - 1.0) * intensity +
      beta * beta_exp * (alpha_exp - 1.0) * eta * eta * sigma * sigma
    let g2 = 3.0 *
      (
        @core_math.exp((alpha + beta) * t) * variance_term * variance_term +
        16.0 *
        alpha *
        alpha *
        beta *
        @core_math.exp((5.0 * alpha + 3.0 * beta) * t) *
        intensity *
        @core_math.sinh(2.0 * beta * t)
      ) /
      (
        4.0 *
        alpha *
        alpha *
        beta *
        beta *
        @core_math.exp(5.0 * (alpha + beta) * t) *
        eta *
        eta *
        eta *
        eta
      ) /
      (std_dev * std_dev * std_dev * std_dev) -
      3.0
    let d = (@core_math.ln(forward / strike) + 0.5 * std_dev * std_dev) /
      std_dev
    let density = @distributions.NormalDistribution::new().evaluate(d)
    let q3 = 1.0 / 6.0 * forward * std_dev * (2.0 * std_dev - d) * density
    let q4 = 1.0 /
      24.0 *
      forward *
      std_dev *
      (d * d - 3.0 * d * std_dev - 1.0) *
      density
    let q5 = 10.0 /
      720.0 *
      forward *
      std_dev *
      (
        d * d * d * d -
        5.0 * d * d * d * std_dev -
        6.0 * d * d +
        15.0 * d * std_dev +
        3.0
      ) *
      density
    let third = black + g1 * q3
    let fourth = third + g2 * q4
    let rubinstein = fourth + g1 * g1 * q5
    let implied_volatility = fn(price) raise {
      @formulas.black_formula_implied_std_dev_li_rs(
        @valuation.Call,
        strike,
        forward,
        price,
        discount=1.0,
      ) /
      t.sqrt()
    }
    let expected_volatility = implied_volatility(expected)
    for
      row in [
        ("Second Order", black, 0.01),
        ("Third Order", third, 0.0075),
        ("Fourth Order", fourth, 0.005),
        ("Rubinstein", rubinstein, 0.004),
      ] {
      let (method, price, tolerance) = row
      let calculated = implied_volatility(price)
      assert_true(
        (calculated - expected_volatility).abs() <= tolerance,
        msg="\{method}: calculated \{calculated}, expected \{expected_volatility}",
      )
    }
  })
}
