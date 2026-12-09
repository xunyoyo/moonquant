// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mcdigitalengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mceuropeanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/mceuropeanhestonengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2003 Neil Firth
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2007, 2008 StatPro Italia srl
// Copyright (C) 2007 StatPro Italia srl

///|
fn halton_test_generator(
  dimension : Int32,
  seed : UInt64,
) -> @randomnumbers.InverseCumulativeRsg[
  @randomnumbers.HaltonRsg,
  @distributions.InverseCumulativeNormal,
] raise @base.QlError {
  @randomnumbers.InverseCumulativeRsg::with_inverse_cumulative(
    @randomnumbers.HaltonRsg::new(
      dimension,
      seed~,
      random_start=false,
      random_shift=false,
    ),
    @distributions.InverseCumulativeNormal::new(),
  )
}

///|
fn mc_policy_test_price(
  option : @options.VanillaOption,
  engine : &@instruments.OneAssetOptionEngine,
) -> (Double, Double?) raise {
  option.set_pricing_engine(engine)
  let price = @valuation.Instrument::npv(option)
  let results = @instruments.OneAssetOptionEngine::core(engine).get_results()
  (price, results.instrument_results.error_estimate)
}

///|
fn assert_mc_tolerance_rejected(
  build : () -> Unit raise @base.QlError,
) -> Unit raise {
  try build() catch {
    @base.Requirement(message) =>
      assert_eq(
        message, "chosen random generator policy does not allow an error estimate",
      )
    error => raise error
  } noraise {
    _ => fail("the factory accepted tolerance for a low-discrepancy strategy")
  }
}

///|
test "MCDigitalEngine uses the last selected path policy" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = digital_test_process(today, 95.0, 0.02, 0.05, 0.20)
    let process = market
    let expiry = today.add_days(180)
    let payoff = @instruments.CashOrNothingPayoff::new(
      @valuation.Call,
      100.0,
      15.0,
    )
    let exercise = @valuation.AmericanExercise::new(today, expiry)
    let option = @options.VanillaOption::new(payoff, exercise)

    let halton_calls = Ref(0)
    let pseudo_calls = Ref(0)
    let halton : @vanilla_mc.MCPathSourcePolicy[@montecarlo.Path] = {
      make_source: (dimension, seed, process, grid, brownian_bridge) => {
        halton_calls.val += 1
        let generator = halton_test_generator(dimension, seed)
        @montecarlo.McPathSource::from_path_generator(
          @montecarlo.PathGenerator::with_time_grid(
            process, grid, generator, brownian_bridge,
          ),
        )
      },
      allows_error_estimate: false,
    }
    let custom_pseudo : @vanilla_mc.MCPathSourcePolicy[@montecarlo.Path] = {
      make_source: (dimension, seed, process, grid, brownian_bridge) => {
        pseudo_calls.val += 1
        let generator = @randomnumbers.pseudo_random().make_sequence_generator(
          dimension,
          seed~,
        )
        @montecarlo.McPathSource::from_path_generator(
          @montecarlo.PathGenerator::with_time_grid(
            process, grid, generator, brownian_bridge,
          ),
        )
      },
      allows_error_estimate: true,
    }
    let builder = () => {
      @vanilla_mc.MakeMCDigitalEngine::new(process)
      .with_steps(10)
      .with_samples(256)
      .with_seed(7UL)
    }
    let (pseudo_price, pseudo_error) = mc_policy_test_price(
      option,
      builder().operator(),
    )
    assert_true(pseudo_error is Some(_))
    let (low_price, low_error) = mc_policy_test_price(
      option,
      builder().with_low_discrepancy().operator(),
    )
    assert_true(low_error is None)
    assert_true(pseudo_price != low_price)

    let switched_to_pseudo = builder()
      .with_path_source_policy(halton)
      .with_pseudo_random()
      .operator()
    assert_eq(
      mc_policy_test_price(option, switched_to_pseudo),
      (pseudo_price, pseudo_error),
    )
    let switched_to_low = builder()
      .with_path_source_policy(custom_pseudo)
      .with_low_discrepancy()
      .operator()
    assert_eq(
      mc_policy_test_price(option, switched_to_low),
      (low_price, low_error),
    )
    assert_eq(halton_calls.val, 0)
    assert_eq(pseudo_calls.val, 0)

    let custom_last = builder()
      .with_pseudo_random()
      .with_path_source_policy(halton)
      .operator()
    let (_, custom_error) = mc_policy_test_price(option, custom_last)
    assert_true(custom_error is None)
    assert_eq(halton_calls.val, 1)

    let direct_custom = @vanilla_mc.MCDigitalEngine::new(
      process,
      10,
      @base.null(),
      false,
      false,
      256,
      @base.null(),
      1000000,
      7UL,
      low_discrepancy=true,
      path_source_policy=custom_pseudo,
    )
    assert_eq(
      mc_policy_test_price(option, direct_custom),
      (pseudo_price, pseudo_error),
    )
    assert_eq(pseudo_calls.val, 1)

    let direct_tolerance = @vanilla_mc.MCDigitalEngine::new(
      process,
      10,
      @base.null(),
      false,
      false,
      @base.null(),
      0.10,
      1000000,
      7UL,
      low_discrepancy=true,
    )
    let config = direct_tolerance.state.configuration
    assert_eq(config.time_steps(), 10)
    assert_eq(config.required_tolerance(), 0.10)
    assert_eq(config.required_samples(), @base.null())
    assert_eq(config.max_samples(), 1000000)

    let tolerance_builder = @vanilla_mc.MakeMCDigitalEngine::new(process)
      .with_steps(10)
      .with_path_source_policy(custom_pseudo)
      .with_absolute_tolerance(0.10)
    assert_mc_tolerance_rejected(() => {
      ignore(tolerance_builder.with_low_discrepancy())
    })
    assert_mc_tolerance_rejected(() => {
      ignore(
        @vanilla_mc.MakeMCDigitalEngine::new(process)
        .with_low_discrepancy()
        .with_absolute_tolerance(0.10),
      )
    })
  })
}

///|
test "MCEuropeanEngine uses the last selected path policy" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = digital_test_process(today, 100.0, 0.02, 0.05, 0.20)
    let process = market
    let expiry = today.add_days(180)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let option = @options.VanillaOption::new(payoff, exercise)

    let halton_calls = Ref(0)
    let pseudo_calls = Ref(0)
    let halton : @vanilla_mc.MCPathSourcePolicy[@montecarlo.Path] = {
      make_source: (dimension, seed, process, grid, brownian_bridge) => {
        halton_calls.val += 1
        let generator = halton_test_generator(dimension, seed)
        @montecarlo.McPathSource::from_path_generator(
          @montecarlo.PathGenerator::with_time_grid(
            process, grid, generator, brownian_bridge,
          ),
        )
      },
      allows_error_estimate: false,
    }
    let custom_pseudo : @vanilla_mc.MCPathSourcePolicy[@montecarlo.Path] = {
      make_source: (dimension, seed, process, grid, brownian_bridge) => {
        pseudo_calls.val += 1
        let generator = @randomnumbers.pseudo_random().make_sequence_generator(
          dimension,
          seed~,
        )
        @montecarlo.McPathSource::from_path_generator(
          @montecarlo.PathGenerator::with_time_grid(
            process, grid, generator, brownian_bridge,
          ),
        )
      },
      allows_error_estimate: true,
    }
    let builder = () => {
      @vanilla_mc.MakeMCEuropeanEngine::new(process)
      .with_steps(10)
      .with_samples(256)
      .with_seed(7UL)
    }
    let (pseudo_price, pseudo_error) = mc_policy_test_price(
      option,
      builder().operator(),
    )
    assert_true(pseudo_error is Some(_))
    let (low_price, low_error) = mc_policy_test_price(
      option,
      builder().with_low_discrepancy().operator(),
    )
    assert_true(low_error is None)
    assert_true(pseudo_price != low_price)

    let switched_to_pseudo = builder()
      .with_path_source_policy(halton)
      .with_pseudo_random()
      .operator()
    assert_eq(
      mc_policy_test_price(option, switched_to_pseudo),
      (pseudo_price, pseudo_error),
    )
    let switched_to_low = builder()
      .with_path_source_policy(custom_pseudo)
      .with_low_discrepancy()
      .operator()
    assert_eq(
      mc_policy_test_price(option, switched_to_low),
      (low_price, low_error),
    )
    assert_eq(halton_calls.val, 0)
    assert_eq(pseudo_calls.val, 0)

    let custom_last = builder()
      .with_pseudo_random()
      .with_path_source_policy(halton)
      .operator()
    let (_, custom_error) = mc_policy_test_price(option, custom_last)
    assert_true(custom_error is None)
    assert_eq(halton_calls.val, 1)

    let direct_custom = @vanilla_mc.MCEuropeanEngine::new(
      process,
      10,
      @base.null(),
      false,
      false,
      256,
      @base.null(),
      1000000,
      7UL,
      low_discrepancy=true,
      path_source_policy=custom_pseudo,
    )
    assert_eq(
      mc_policy_test_price(option, direct_custom),
      (pseudo_price, pseudo_error),
    )
    assert_eq(pseudo_calls.val, 1)

    let direct_tolerance = @vanilla_mc.MCEuropeanEngine::new(
      process,
      10,
      @base.null(),
      false,
      false,
      @base.null(),
      0.10,
      1000000,
      7UL,
      low_discrepancy=true,
    )
    let config = direct_tolerance.state.configuration
    assert_eq(config.time_steps(), 10)
    assert_eq(config.required_tolerance(), 0.10)
    assert_eq(config.required_samples(), @base.null())
    assert_eq(config.max_samples(), 1000000)

    let tolerance_builder = @vanilla_mc.MakeMCEuropeanEngine::new(process)
      .with_steps(10)
      .with_path_source_policy(custom_pseudo)
      .with_absolute_tolerance(0.10)
    assert_mc_tolerance_rejected(() => {
      ignore(tolerance_builder.with_low_discrepancy())
    })
    assert_mc_tolerance_rejected(() => {
      ignore(
        @vanilla_mc.MakeMCEuropeanEngine::new(process)
        .with_low_discrepancy()
        .with_absolute_tolerance(0.10),
      )
    })
  })
}

///|
test "MCEuropeanHestonEngine uses the last selected path policy" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = digital_test_process(today, 100.0, 0.02, 0.05, 0.20)
    let process = @heston.HestonProcess::new(
      market.risk_free_rate(),
      market.dividend_yield(),
      market.state_variable(),
      0.04,
      1.5,
      0.04,
      0.3,
      -0.5,
    )
    let expiry = today.add_days(180)
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(expiry)
    let option = @options.VanillaOption::new(payoff, exercise)

    let halton_calls = Ref(0)
    let pseudo_calls = Ref(0)
    let halton : @vanilla_mc.MCPathSourcePolicy[@montecarlo.MultiPath] = {
      make_source: (dimension, seed, process, grid, brownian_bridge) => {
        halton_calls.val += 1
        let generator = halton_test_generator(dimension, seed)
        @montecarlo.McPathSource::from_multi_path_generator(
          @montecarlo.MultiPathGenerator::new(
            process,
            grid,
            generator,
            brownian_bridge~,
          ),
        )
      },
      allows_error_estimate: false,
    }
    let custom_pseudo : @vanilla_mc.MCPathSourcePolicy[@montecarlo.MultiPath] = {
      make_source: (dimension, seed, process, grid, brownian_bridge) => {
        pseudo_calls.val += 1
        let generator = @randomnumbers.pseudo_random().make_sequence_generator(
          dimension,
          seed~,
        )
        @montecarlo.McPathSource::from_multi_path_generator(
          @montecarlo.MultiPathGenerator::new(
            process,
            grid,
            generator,
            brownian_bridge~,
          ),
        )
      },
      allows_error_estimate: true,
    }
    let builder = () => {
      @vanilla_mc.MakeMCEuropeanHestonEngine::new(process)
      .with_steps(10)
      .with_samples(256)
      .with_seed(7UL)
    }
    let (pseudo_price, pseudo_error) = mc_policy_test_price(
      option,
      builder().operator(),
    )
    assert_true(pseudo_error is Some(_))
    let (low_price, low_error) = mc_policy_test_price(
      option,
      builder().with_low_discrepancy().operator(),
    )
    assert_true(low_error is None)
    assert_true(pseudo_price != low_price)

    let switched_to_pseudo = builder()
      .with_path_source_policy(halton)
      .with_pseudo_random()
      .operator()
    assert_eq(
      mc_policy_test_price(option, switched_to_pseudo),
      (pseudo_price, pseudo_error),
    )
    let switched_to_low = builder()
      .with_path_source_policy(custom_pseudo)
      .with_low_discrepancy()
      .operator()
    assert_eq(
      mc_policy_test_price(option, switched_to_low),
      (low_price, low_error),
    )
    assert_eq(halton_calls.val, 0)
    assert_eq(pseudo_calls.val, 0)

    let custom_last = builder()
      .with_pseudo_random()
      .with_path_source_policy(halton)
      .operator()
    let (_, custom_error) = mc_policy_test_price(option, custom_last)
    assert_true(custom_error is None)
    assert_eq(halton_calls.val, 1)

    let direct_custom = @vanilla_mc.MCEuropeanHestonEngine::new(
      process,
      10,
      @base.null(),
      false,
      256,
      @base.null(),
      1000000,
      7UL,
      low_discrepancy=true,
      path_source_policy=custom_pseudo,
    )
    assert_eq(
      mc_policy_test_price(option, direct_custom),
      (pseudo_price, pseudo_error),
    )
    assert_eq(pseudo_calls.val, 1)

    let direct_tolerance = @vanilla_mc.MCEuropeanHestonEngine::new(
      process,
      10,
      @base.null(),
      false,
      @base.null(),
      0.10,
      1000000,
      7UL,
      low_discrepancy=true,
    )
    let config = direct_tolerance.state.configuration
    assert_eq(config.time_steps(), 10)
    assert_eq(config.required_tolerance(), 0.10)
    assert_eq(config.required_samples(), @base.null())
    assert_eq(config.max_samples(), 1000000)

    let tolerance_builder = @vanilla_mc.MakeMCEuropeanHestonEngine::new(process)
      .with_steps(10)
      .with_path_source_policy(custom_pseudo)
      .with_absolute_tolerance(0.10)
    assert_mc_tolerance_rejected(() => {
      ignore(tolerance_builder.with_low_discrepancy())
    })
    assert_mc_tolerance_rejected(() => {
      ignore(
        @vanilla_mc.MakeMCEuropeanHestonEngine::new(process)
        .with_low_discrepancy()
        .with_absolute_tolerance(0.10),
      )
    })
  })
}
