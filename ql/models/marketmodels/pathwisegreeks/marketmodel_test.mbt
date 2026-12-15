// Ported from QuantLib v1.44 test-suite/marketmodel.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2008 Mark Joshi
// Copyright (C) 2012 Peter Caspers

///|
priv struct MarketFixture {
  times : Array[Double]
  payments : Array[Double]
  accruals : Array[Double]
  forwards : Array[Double]
  discounts : Array[Double]
  vols : Array[Double]
}

///|
fn discounts_for(
  forwards : Array[Double],
  accruals : Array[Double],
) -> Array[Double] {
  let discounts = [0.95]
  for i, forward in forwards {
    discounts.push(discounts[i] / (1.0 + forward * accruals[i]))
  }
  discounts
}

///|
fn market_fixture() -> MarketFixture {
  let times = Array::makei(10, i => 0.5 * (i + 1).to_double())
  let accruals = Array::make(9, 0.5)
  let forwards = Array::makei(9, i => 0.03 + 0.001 * i.to_double())
  {
    times,
    accruals,
    forwards,
    payments: times[1:].to_owned(),
    discounts: discounts_for(forwards, accruals),
    vols: [
      0.15541283, 0.18719678, 0.20890740, 0.22318179, 0.23212717, 0.23731450, 0.23988649,
      0.24066384, 0.24023111,
    ],
  }
}

///|
fn MarketFixture::model(
  self : Self,
  evolution : @marketmodels.EvolutionDescription,
  factors : Int32,
  abcd~ : Bool,
  normal~ : Bool = false,
  forward_bump~ : Double = 0.0,
  vol_bump~ : Double = 0.0,
) -> &@marketmodels.MarketModel raise {
  let corr = @correlations.ExponentialForwardCorrelation::new(self.times)
  let vols = Array::makei(self.vols.length(), i => {
    (if normal { self.vols[i] * self.forwards[i] } else { self.vols[i] }) +
    vol_bump
  })
  let bumped = self.forwards.map(f => f + forward_bump)
  let displ = Array::make(vols.length(), 0.0)
  if abcd {
    @models.AbcdVol::new(
      0.0, 0.0, 1.0, 1.0, vols, corr, evolution, factors, bumped, displ,
    )
    as &@marketmodels.MarketModel
  } else {
    @models.FlatVol::new(vols, corr, evolution, factors, bumped, displ)
    as &@marketmodels.MarketModel
  }
}

///|
fn MarketFixture::simulate(
  self : Self,
  evolver : &@marketmodels.MarketModelEvolver,
  product : &@marketmodels.MarketModelMultiProduct,
) -> @statistics.SequenceStatisticsInc raise {
  let engine = @marketmodels.AccountingEngine::new(
    evolver,
    product,
    self.discounts[evolver.numeraires()[0]],
  )
  let stats : @statistics.SequenceStatisticsInc = @statistics.GenericSequenceStatistics::new(
    dimension=product.number_of_products(),
  )
  engine.multiplePathValues(stats, 32767)
  stats
}

///|
test "marketmodel.cpp::testInverseFloater" {
  let f = market_fixture()
  let n = f.forwards.length()
  let strikes = Array::make(n, 0.1)
  let multipliers = Array::make(n, 2.0)
  let spreads = Array::make(n, 0.002)
  let product = @multistep.MultiStepInverseFloater::new(
    f.times,
    f.accruals,
    f.accruals,
    strikes,
    multipliers,
    spreads,
    f.payments,
  )
  let pathwise = @pathwisegreeks.MarketModelPathwiseInverseFloater::new(
    f.times,
    f.accruals,
    f.accruals,
    strikes,
    multipliers,
    spreads,
    f.payments,
  )
  let composite : &@products.MarketModelComposite = @products.MultiProductComposite::new()
  composite.add(product)
  composite.add(@multistep.MultiProductPathwiseWrapper::new(pathwise))
  composite.finalize()
  let evolution = composite.evolution_checked()
  let nums = @marketmodels.moneyMarketMeasure(evolution)
  for abcd in [false, true] {
    // v1.44 requests normal input volatilities and a lognormal Pc evolver.
    let model = f.model(evolution, 3, abcd~, normal=true)
    let evolver = @evolvers.LogNormalFwdRatePc::new(
      model,
      @browniangenerators.MTBrownianGeneratorFactory::new(seed=42),
      nums,
    )
    let stats = f.simulate(evolver, composite)
    let mut expected = 0.0
    for i, forward in f.forwards {
      let std_dev = model.total_covariance(i)[(i, i)].sqrt()
      let floating = f.accruals[i] * (forward + spreads[i]) * f.discounts[i + 1]
      let inverse = 2.0 *
        f.accruals[i] *
        f.discounts[i + 1] *
        @formulas.black_formula(Put, strikes[i] / 2.0, forward, std_dev)
      expected += floating - inverse
    }
    let means = stats.mean()
    @testkit.assert_golden(
      means[0],
      expected,
      atol=4.0 * stats.errorEstimate()[0],
      rtol=0.0,
    )
    @testkit.assert_golden(means[0], means[1], atol=1.0e-12, rtol=0.0)
  }
}

///|
test "marketmodel.cpp::testPathwiseGreeks" {
  let f = market_fixture()
  let n = f.forwards.length()
  let products : Array[&@marketmodels.MarketModelPathwiseMultiProduct] = [
    @pathwisegreeks.MarketModelPathwiseMultiCaplet::new(
      f.times,
      f.accruals,
      f.payments,
      f.forwards,
    ),
    @pathwisegreeks.MarketModelPathwiseMultiDeflatedCaplet::new(
      f.times,
      f.accruals,
      f.payments,
      f.forwards,
    ),
  ]
  for product in products {
    let evolution = product.evolution()
    let model = f.model(evolution, 2, abcd=true)
    let nums = @marketmodels.moneyMarketMeasure(evolution)
    let evolver = @evolvers.LogNormalFwdRateEuler::new(
      model,
      @browniangenerators.MTBrownianGeneratorFactory::new(seed=42),
      nums,
    )
    let engine = @pathwisegreeks.PathwiseAccountingEngine::new(
      evolver,
      product,
      model,
      f.discounts[nums[0]],
    )
    let stats : @statistics.SequenceStatisticsInc = @statistics.GenericSequenceStatistics::new(
      dimension=n * (n + 1),
    )
    engine.multiplePathValues(stats, 32767)
    let means = stats.mean()
    let errors = stats.errorEstimate()
    fn price(
      i : Int32,
      forwards : Array[Double],
      discounts : Array[Double],
    ) -> Double raise {
      @formulas.BlackCalculator::new(
        Call,
        f.forwards[i],
        forwards[i],
        f.vols[i] * f.times[i].sqrt(),
        discount=discounts[i + 1] * f.accruals[i],
      ).value()
    }
    for i in 0..<n {
      @testkit.assert_golden(
        means[i],
        price(i, f.forwards, f.discounts),
        atol=3.5 * errors[i],
        rtol=0.0,
      )
    }
    for j in 0..<n {
      let bump = 1.0e-6
      let up = f.forwards.copy()
      let down = f.forwards.copy()
      up[j] += bump
      down[j] -= bump
      let dup = discounts_for(up, f.accruals)
      let ddn = discounts_for(down, f.accruals)
      for i in 0..<n {
        let delta = (price(i, up, dup) - price(i, down, ddn)) / (2.0 * bump)
        let index = (i + 1) * n + j
        if errors[index] > 0.0 {
          @testkit.assert_golden(
            means[index],
            delta,
            atol=3.5 * errors[index],
            rtol=0.0,
          )
        } else {
          assert_true((means[index] - delta).abs() < 1.0e-10)
        }
      }
    }
  }
}

///|
test "marketmodel.cpp::testAbcdVolatilityFit" {
  let f = market_fixture()
  let fixings = f.times[:9].to_owned()
  let fit = @parametric.AbcdCalibration::new(fixings, f.vols)
  let before = fit.error()
  fit.compute()
  assert_true(fit.error() < before)
  for k in fit.k(fixings, f.vols) {
    @testkit.assert_golden(k, 1.0, atol=3.0e-4, rtol=0.0)
  }
}

///|
test "marketmodel.cpp::testAbcdVolatilityCompare" {
  let f = market_fixture()
  let lm : &@libormarketmodels.LmVolatilityModel = @libormarketmodels.LmExtLinearExponentialVolModel::new(
    f.times,
    0.1677,
    0.5403,
    0.1710,
    0.0597,
  )
  let abcd = @parametric.AbcdFunction::new(
    a=0.0597,
    b=0.1677,
    c=0.5403,
    d=0.1710,
  )
  for i, t1 in f.times {
    for j, t2 in f.times {
      for t = 0.0; t < t1.min(t2); t = t + 0.5 {
        @testkit.assert_golden(
          lm.integratedVariance(i, j, t, @linear_algebra.QlArray::new(0)),
          abcd.integrated_covariance(0.0, t, t1, t2),
          atol=1.0e-10,
          rtol=0.0,
        )
      }
    }
  }
}

///|
test "marketmodel.cpp::testAbcdVolatilityIntegration" {
  let a = -0.0597
  let b = 0.1677
  let c = 0.5403
  let d = 0.1710
  let abcd = @parametric.AbcdFunction::new(a~, b~, c~, d~)
  let si : &@integrals.Integrator = @integrals.SegmentIntegral::new(20000)
  for i in 0..<10 {
    let t1 = 0.5 * (1 + i).to_double()
    for k in 0..<(10 - i) {
      let t2 = 0.5 * (1 + k).to_double()
      let squared = @parametric.AbcdSquared::new(a, b, c, d, t1, t2)
      for j in 0..<10 {
        let low = 0.5 * j.to_double()
        for l in 0..<(10 - j) {
          let high = low + 0.5 * l.to_double()
          let numerical = si.call(x => squared.evaluate(x), low, high)
          let analytic = abcd.integrated_covariance(low, high, t1, t2)
          @testkit.assert_golden(analytic, numerical, atol=1.0e-4, rtol=0.0)
          if t1 == t2 {
            @testkit.assert_golden(
              analytic,
              abcd.variance(low, high, t1),
              atol=1.0e-14,
              rtol=0.0,
            )
          }
        }
      }
    }
  }
}

///|
test "marketmodel.cpp::testAbcdDegenerateCases" {
  for (a, c, d) in [(0.0, 1.0e-15, 1.0), (1.0, 1.0e-50, 0.0)] {
    let cov = @parametric.AbcdFunction::new(a~, b=0.0, c~, d~).integrated_covariance(
      0.0, 1.0, 1.0, 1.0,
    )
    assert_true(cov.is_finite())
    @testkit.assert_golden(cov, 1.0, atol=1.0e-14, rtol=0.0)
  }
}

///|
test "marketmodel.cpp::testIsInSubset" {
  let set = Array::makei(100, i => i.to_double())
  let subset = Array::makei(100, i => 100.0 + i.to_double())
  assert_eq(@marketmodels.isInSubset(set, subset), Array::make(100, false))
}

///|
test "marketmodel.cpp::testDriftCalculator" {
  let f = market_fixture()
  let n = f.forwards.length()
  let evolution = @marketmodels.EvolutionDescription::new(f.times)
  let nums = @marketmodels.moneyMarketPlusMeasure(evolution, offset=5)
  let alive = evolution.first_alive_rate()
  for abcd in [false, true] {
    let model = f.model(evolution, n, abcd~)
    for step in 0..<n {
      for h in alive[step]..<n {
        let calc = @driftcomputation.LMMDriftCalculator::new(
          model.pseudo_root(step),
          model.displacements(),
          evolution.rate_taus(),
          nums[h],
          alive[step],
        )
        let plain = Array::make(n, 0.0)
        let reduced = plain.copy()
        calc.compute_plain_forwards(f.forwards, plain)
        calc.compute_reduced_forwards(f.forwards, reduced)
        for i in 0..<n {
          @testkit.assert_golden(plain[i], reduced[i], atol=1.0e-16, rtol=0.0)
        }
      }
    }
  }
}

///|
test "marketmodel.cpp::testCovariance" {
  let times = Array::makei(10, i => (i + 1).to_double())
  let c = @correlations.exponentialCorrelations(
    times,
    long_term_corr=0.5,
    beta=0.2,
    gamma=1.0,
    time=0.0,
  )
  let corr = @correlations.ExponentialForwardCorrelation::new(times)
  let vols = Array::make(9, 1.0)
  let rates = Array::make(9, 0.0)
  for
    steps in [
      [9.0],
      times[:9].to_owned(),
      Array::makei(18, i => 0.5 * (i + 1).to_double()),
      [0.3, 1.3, 2.0, 4.5, 8.2],
    ] {
    let evolution = @marketmodels.EvolutionDescription::new(
      times,
      evolution_times=steps,
    )
    let models : Array[&@marketmodels.MarketModel] = [
      @models.FlatVol::new(vols, corr, evolution, 9, rates, rates),
      @models.AbcdVol::new(
        1.0, 0.0, 1.0e-50, 0.0, vols, corr, evolution, 9, rates, rates,
      ),
    ]
    for model in models {
      for i, t in steps {
        let dt = t - (if i == 0 { 0.0 } else { steps[i - 1] })
        let cov = model.covariance(i)
        for x in 0..<9 {
          for y in 0..<9 {
            if times[x].min(times[y]) >= t {
              @testkit.assert_golden(
                cov[(x, y)],
                c[(x, y)] * dt,
                atol=1.0e-14,
                rtol=0.0,
              )
            }
          }
        }
      }
    }
  }
}

///|
test "marketmodel.cpp::testPeriodAdapter" {
  let f = market_fixture()
  let cs = @curvestates.LMMCurveState::new(f.times)
  cs.set_on_forward_rates(f.forwards)
  let big = @curvestates.restrict_curve_state(cs, 2, 0)
  let n = big.number_of_rates()
  let payments = big.rate_times()[:n].to_owned()
  let cap_payoffs : Array[&@payoffs.StrikedTypePayoff] = []
  let swap_payoffs : Array[&@payoffs.StrikedTypePayoff] = []
  for i in 0..<n {
    cap_payoffs.push(
      @payoffs.PlainVanillaPayoff::new(Call, big.forward_rate(i)),
    )
    swap_payoffs.push(
      @payoffs.PlainVanillaPayoff::new(Call, big.coterminal_swap_rate(i)),
    )
  }
  let product : &@marketmodels.MarketModelMultiProduct = @multistep.MultiStepPeriodCapletSwaptions::new(
    f.times,
    payments,
    payments,
    cap_payoffs,
    swap_payoffs,
    2,
    0,
  )
  let model = f.model(product.evolution(), 5, abcd=true)
  let forward : &@marketmodels.MarketModel = @models.FwdPeriodAdapter::new(
    model,
    2,
    0,
    [],
  )
  let swap : &@marketmodels.MarketModel = @models.FwdToCotSwapAdapter::new(
    forward,
  )
  let fc = forward.total_covariance(forward.number_of_steps() - 1)
  let sc = swap.total_covariance(swap.number_of_steps() - 1)
  let factory = @browniangenerators.SobolBrownianGeneratorFactory::new(
    Diagonal,
    seed=42,
  )
  let stats = f.simulate(
    @evolvers.LogNormalFwdRatePc::new(
      model,
      factory,
      product.suggested_numeraires(),
    ),
    product,
  )
  let means = stats.mean()
  let errors = stats.errorEstimate()
  assert_eq(means.length(), 2 * n)
  for i in 0..<n {
    let cap = @formulas.BlackCalculator::from_payoff(
      cap_payoffs[i],
      big.forward_rate(i),
      fc[(i, i)].sqrt(),
      discount=f.discounts[0] *
        big.discount_ratio(i + 1, 0) *
        big.rate_taus()[i],
    ).value()
    let sw = @formulas.BlackCalculator::from_payoff(
      swap_payoffs[i],
      big.coterminal_swap_rate(i),
      sc[(i, i)].sqrt(),
      discount=f.discounts[0] * big.coterminal_swap_annuity(0, i),
    ).value()
    @testkit.assert_golden(means[i], cap, atol=4.0 * errors[i], rtol=0.0)
    @testkit.assert_golden(means[n + i], sw, atol=4.0 * errors[n + i], rtol=0.0)
  }
}

///|
priv enum TestEvolver {
  Pc
  Balland
  Ipc
  NormalPc
}

///|
fn TestEvolver::make(
  self : Self,
  model : &@marketmodels.MarketModel,
  factory : &@marketmodels.BrownianGeneratorFactory,
  nums : Array[Int32],
  initial_step~ : Int32 = 0,
) -> &@marketmodels.MarketModelEvolver raise {
  match self {
    Pc =>
      @evolvers.LogNormalFwdRatePc::new(model, factory, nums, initial_step~)
      as &@marketmodels.MarketModelEvolver
    Balland =>
      @evolvers.LogNormalFwdRateBalland::new(
        model,
        factory,
        nums,
        initial_step~,
      )
      as &@marketmodels.MarketModelEvolver
    Ipc =>
      @evolvers.LogNormalFwdRateIpc::new(model, factory, nums, initial_step~)
      as &@marketmodels.MarketModelEvolver
    NormalPc =>
      @evolvers.NormalFwdRatePc::new(model, factory, nums, initial_step~)
      as &@marketmodels.MarketModelEvolver
  }
}

///|
fn one_step_repricing(normal~ : Bool) -> Unit raise {
  let f = market_fixture()
  let n = f.forwards.length()
  let strikes = f.forwards.map(x => x + 0.01)
  let payoffs : Array[&@valuation.Payoff] = f.forwards.map(x => {
    @payoffs.PlainVanillaPayoff::new(Call, x)
  })
  let product : &@products.MarketModelComposite = @products.MultiProductComposite::new()
  product.add(
    @onestep.OneStepForwards::new(f.times, f.accruals, f.payments, strikes),
  )
  product.add(
    @onestep.OneStepOptionlets::new(f.times, f.accruals, f.payments, payoffs),
  )
  product.finalize()
  let evolution = product.evolution_checked()
  for abcd in [false, true] {
    let model = f.model(evolution, n, abcd~, normal~)
    for
      nums in [
        @marketmodels.moneyMarketMeasure(evolution),
        @marketmodels.terminalMeasure(evolution),
      ] {
      let terminal = @marketmodels.isInTerminalMeasure(evolution, nums)
      let kinds : Array[TestEvolver] = if normal {
        if terminal {
          [NormalPc]
        } else {
          []
        }
      } else if terminal {
        [Pc, Balland, Ipc]
      } else {
        [Pc, Balland]
      }
      for kind in kinds {
        let stats = f.simulate(
          kind.make(
            model,
            @browniangenerators.MTBrownianGeneratorFactory::new(seed=42),
            nums,
          ),
          product,
        )
        let means = stats.mean()
        let errors = stats.errorEstimate()
        let mut min_error = @base.QL_MAX_REAL
        let mut max_error = @base.QL_MIN_REAL
        for i, rate in f.forwards {
          let annuity = f.accruals[i] * f.discounts[i + 1]
          let std_dev = f.vols[i] * f.times[i].sqrt()
          let cap = if normal {
            @formulas.bachelier_black_formula(
              Call,
              rate,
              rate,
              rate * f.vols[i] * f.times[i].sqrt(),
              discount=annuity,
            )
          } else {
            @formulas.BlackCalculator::new(
              Call,
              rate,
              rate,
              std_dev,
              discount=annuity,
            ).value()
          }
          for
            z in [
              (means[i] - (rate - strikes[i]) * annuity) / errors[i],
              (means[n + i] - cap) / errors[n + i],
            ] {
            if z > max_error {
              max_error = z
            } else if z < min_error {
              min_error = z
            }
          }
        }
        assert_true(
          min_error <= 0.0 &&
          max_error >= 0.0 &&
          min_error >= -2.50 &&
          max_error <= 2.50,
          msg="one-step errors [\{min_error}, \{max_error}]",
        )
      }
    }
  }
}

///|
test "marketmodel.cpp::testOneStepForwardsAndOptionlets" {
  one_step_repricing(normal=false)
}

///|
test "marketmodel.cpp::testOneStepNormalForwardsAndOptionlets" {
  one_step_repricing(normal=true)
}

///|
priv enum ExerciseMethod {
  Naif
  LS
  Anderson
}

///|
fn callable_swap(
  method : ExerciseMethod,
  abcd : Bool,
  factors : Int32,
  kind : TestEvolver,
) -> Unit raise {
  let f = market_fixture()
  let payer = @multistep.MultiStepSwap::new(
    f.times,
    f.accruals,
    f.accruals,
    f.payments,
    0.04,
  )
  let receiver = @multistep.MultiStepSwap::new(
    f.times,
    f.accruals,
    f.accruals,
    f.payments,
    0.04,
    payer=false,
  )
  let exercise_times = f.times[:f.forwards.length()].to_owned()
  let triggers = Array::make(exercise_times.length(), 0.04)
  let naif = @callability.SwapRateTrigger::new(
    f.times,
    triggers,
    exercise_times,
  ).as_exercise_strategy()
  let rebate = @callability.NothingExerciseValue::new(f.times)
  let control = @callability.NothingExerciseValue::new(f.times)
  let rebate_product = @multistep.ExerciseAdapter::new(rebate)
  let dummy = @multistep.CallSpecifiedMultiProduct::new(
    receiver,
    naif,
    rebate=rebate_product,
  )
  let evolution = dummy.evolution()
  let nums = match method {
    Naif => @marketmodels.moneyMarketPlusMeasure(evolution, offset=5)
    LS => @marketmodels.moneyMarketMeasure(evolution)
    Anderson => @marketmodels.terminalMeasure(evolution)
  }
  let model = f.model(evolution, factors, abcd~)
  let lower = kind.make(
    model,
    @browniangenerators.SobolBrownianGeneratorFactory::new(Diagonal, seed=42),
    nums,
  )
  let strategy = match method {
    Naif => naif
    LS => {
      let basis = @callability.SwapBasisSystem::new(f.times, exercise_times)
      let nodes = []
      let coefficients = []
      @callability.collectNodeData(
        lower, receiver, basis, rebate, control, 8191, nodes,
      )
      ignore(
        @montecarlo.generic_longstaff_schwartz_regression(nodes, coefficients),
      )
      @callability.LongstaffSchwartzExerciseStrategy::new(
        basis, coefficients, evolution, nums, rebate, control,
      ).as_exercise_strategy()
    }
    Anderson => {
      let form = @callability.TriggeredSwapExercise::new(
        f.times,
        exercise_times,
        triggers,
      )
      let nodes = []
      let parameters = []
      @callability.collectNodeData(
        lower, receiver, form, rebate, control, 8191, nodes,
      )
      let criteria = @optimization.EndCriteria::new(
        1000, 100, 1.0e-8, 1.0e-16, 1.0e-8,
      )
      let estimate = @montecarlo.generic_early_exercise_optimization(
          nodes,
          form,
          parameters,
          criteria,
          @optimization.Simplex::new(0.01),
        ) *
        f.discounts[nums[0]]
      assert_true(estimate.is_finite())
      @callability.ParametricExerciseAdapter::new(form, parameters).as_exercise_strategy()
    }
  }
  let bermudan = @multistep.CallSpecifiedMultiProduct::new(
    @multistep.MultiStepNothing::new(evolution),
    strategy,
    rebate=payer,
  )
  let callable = @multistep.CallSpecifiedMultiProduct::new(
    receiver,
    strategy,
    rebate=rebate_product,
  )
  let products : &@products.MarketModelComposite = @products.MultiProductComposite::new()
  products.add(payer)
  products.add(receiver)
  products.add(bermudan)
  products.add(callable)
  products.finalize()
  let means = f.simulate(lower, products).mean()
  @testkit.assert_golden(means[1] + means[0], 0.0, atol=1.1e-15, rtol=0.0)
  assert_true(means[2] >= 0.0 && means[3] >= means[1])
  @testkit.assert_golden(means[1] + means[2], means[3], atol=1.1e-15, rtol=0.0)
  let outer = kind.make(
    model,
    @browniangenerators.SobolBrownianGeneratorFactory::new(Diagonal, seed=184),
    nums,
  )
  let inner = []
  for
    s, active in @marketmodels.isInSubset(
      evolution.evolution_times(),
      strategy.exercise_times(),
    ) {
    if active {
      inner.push(
        kind.make(
          model,
          @browniangenerators.MTBrownianGeneratorFactory::new(
            seed=(42 + s).to_uint64(),
          ),
          nums,
          initial_step=s,
        ),
      )
    }
  }
  let upper = @multistep.UpperBoundEngine::new(
    outer,
    inner,
    receiver,
    rebate,
    receiver,
    rebate,
    strategy,
    f.discounts[nums[0]],
  )
  let stats = @statistics.GenericRiskStatistics::new()
  upper.multiplePathValues(stats, 255, 256)
  assert_true(@statistics.ConvergenceStatisticsBase::mean(stats).is_finite())
  assert_true(
    @statistics.ConvergenceStatisticsBase::error_estimate(stats).is_finite(),
  )
}

///|
test "marketmodel.cpp::testCallableSwapNaif" {
  for (abcd, factors, kind) in [(false, 4, Pc), (true, 9, Balland)] {
    callable_swap(Naif, abcd, factors, kind)
  }
}

///|
test "marketmodel.cpp::testCallableSwapLS" {
  for (abcd, factors, kind) in [(false, 4, Pc), (true, 9, Balland)] {
    callable_swap(LS, abcd, factors, kind)
  }
}

///|
test "marketmodel.cpp::testCallableSwapAnderson" {
  for abcd in [false, true] {
    for factors in [4, 8, 9] {
      callable_swap(
        Anderson,
        abcd,
        factors,
        if factors == 4 {
          Pc
        } else {
          Ipc
        },
      )
    }
  }
}

///|
test "marketmodel.cpp::testGreeks" {
  let f = market_fixture()
  let n = f.forwards.length()
  let payoffs : Array[&@valuation.Payoff] = []
  let displaced : Array[&@payoffs.StrikedTypePayoff] = []
  for rate in f.forwards {
    let payoff = @payoffs.CashOrNothingPayoff::new(Call, rate, 0.01)
    payoffs.push(payoff)
    displaced.push(payoff)
  }
  let product : &@marketmodels.MarketModelMultiProduct = @multistep.MultiStepOptionlets::new(
    f.times,
    f.accruals,
    f.payments,
    payoffs,
  )
  let e = product.evolution()
  let nums = @marketmodels.moneyMarketMeasure(e)
  let starts = Array::makei(n, i => i)
  let ends = Array::makei(n, i => i + 1)
  let factory = @browniangenerators.SobolBrownianGeneratorFactory::new(
    Diagonal,
    seed=42,
  )
  let h = 1.0e-6
  let v = 1.0e-4
  for factors in [4, 8, 9] {
    let base_model = f.model(e, factors, abcd=true)
    let base = @evolvers.LogNormalFwdRateEuler::new(base_model, factory, nums)
    let groups : Array[Array[&@marketmodels.ConstrainedEvolver]] = []
    for bumps in [[(-h, 0.0), (h, 0.0)], [(0.0, -v), (0.0, v)]] {
      let group : Array[&@marketmodels.ConstrainedEvolver] = []
      for (df, dv) in bumps {
        let bumped = f.model(
          e,
          factors,
          abcd=true,
          forward_bump=df,
          vol_bump=dv,
        )
        let constrained = @evolvers.LogNormalFwdRateEulerConstrained::new(
          bumped, factory, nums,
        )
        constrained.setConstraintType(starts, ends)
        group.push(constrained)
      }
      groups.push(group)
    }
    let weights = [
      [
        [0.0, -1.0 / (2.0 * h), 1.0 / (2.0 * h)],
        [-2.0 / (h * h), 1.0 / (h * h), 1.0 / (h * h)],
      ],
      [[0.0, -1.0 / (2.0 * v), 1.0 / (2.0 * v)]],
    ]
    let engine = @marketmodels.ProxyGreekEngine::new(
      base,
      groups,
      weights,
      starts,
      ends,
      product,
      f.discounts[nums[0]],
    )
    let stats : @statistics.SequenceStatisticsInc = @statistics.GenericSequenceStatistics::new(
      dimension=n,
    )
    let greek_stats : Array[Array[@statistics.SequenceStatisticsInc]] = weights.map(rows => {
        rows.map(_ => @statistics.GenericSequenceStatistics::new(dimension=n))
      },
    )
    engine.multiplePathValues(stats, greek_stats, 32767)
    let prices = []
    for bump in [-h, 0.0, h] {
      let forwards = f.forwards.map(r => r + bump)
      let discounts = discounts_for(forwards, f.accruals)
      let row = []
      for i in 0..<n {
        row.push(
          @formulas.BlackCalculator::from_payoff(
            displaced[i],
            forwards[i],
            f.vols[i] * f.times[i].sqrt(),
            discount=discounts[i + 1] * f.accruals[i],
          ).value(),
        )
      }
      prices.push(row)
    }
    let means = stats.mean()
    let errors = stats.errorEstimate()
    for i in 0..<n {
      let delta = (prices[2][i] - prices[0][i]) / (2.0 * h)
      let gamma = (prices[2][i] - 2.0 * prices[1][i] + prices[0][i]) / (h * h)
      // The original reports the differences and standard errors without a threshold.
      assert_true(
        (means[i] - prices[1][i]).is_finite() && errors[i].is_finite(),
      )
      for
        (s, ref_value) in [
          (greek_stats[0][0], delta),
          (greek_stats[0][1], gamma),
          (greek_stats[1][0], 0.0),
        ] {
        assert_true(
          (s.mean()[i] - ref_value).is_finite() &&
          s.errorEstimate()[i].is_finite(),
        )
      }
    }
  }
}

///|
fn MarketFixture::multistep_forwards_and_options(
  self : Self,
) -> &@products.MarketModelComposite raise {
  let product : &@products.MarketModelComposite = @products.MultiProductComposite::new()
  product.add(
    @multistep.MultiStepForwards::new(
      self.times,
      self.accruals,
      self.payments,
      self.forwards.map(r => r + 0.01),
    ),
  )
  let payoffs : Array[&@valuation.Payoff] = self.forwards.map(r => {
    @payoffs.PlainVanillaPayoff::new(Call, r)
  })
  product.add(
    @multistep.MultiStepOptionlets::new(
      self.times,
      self.accruals,
      self.payments,
      payoffs,
    ),
  )
  product
}

///|
test "marketmodel.cpp::testAllMultiStepProducts" {
  let f = market_fixture()
  let n = f.forwards.length()
  let product = f.multistep_forwards_and_options()
  product.add(
    @multistep.MultiStepCoinitialSwaps::new(
      f.times,
      f.accruals,
      f.accruals,
      f.payments,
      0.04,
    ),
  )
  product.add(
    @multistep.MultiStepCoterminalSwaps::new(
      f.times,
      f.accruals,
      f.accruals,
      f.payments,
      0.04,
    ),
  )
  let payoffs : Array[&@payoffs.StrikedTypePayoff] = f.forwards.map(r => {
    @payoffs.PlainVanillaPayoff::new(Call, r)
  })
  product.add(
    @multistep.MultiStepCoterminalSwaptions::new(f.times, f.times, payoffs),
  )
  product.finalize()
  let e = product.evolution_checked()
  let cs = @curvestates.LMMCurveState::new(f.times)
  cs.set_on_forward_rates(f.forwards)
  let z = @curvestates.coterminal_swap_zed_matrix(cs, 0.0)
  let full = f.model(e, n, abcd=false)
  let expected = Array::make(5 * n, 0.0)
  let mut coinitial = 0.0
  for i, r in f.forwards {
    let annuity = f.accruals[i] * f.discounts[i + 1]
    expected[i] = (r - (r + 0.01)) * annuity
    expected[n + i] = @formulas.BlackCalculator::new(
      Call,
      r,
      r,
      f.vols[i] * f.times[i].sqrt(),
      discount=annuity,
    ).value()
    coinitial += (r - 0.04) * annuity
    expected[2 * n + i] = coinitial
    let swap_annuity = cs.coterminal_swap_annuity(0, i) * f.discounts[0]
    let swap_rate = cs.coterminal_swap_rate(i)
    expected[3 * n + i] = swap_annuity * (swap_rate - 0.04)
    let cov = z
      .mul_checked(full.total_covariance(i))
      .mul_checked(@linear_algebra.transpose(z))
    expected[4 * n + i] = @formulas.BlackCalculator::new(
      Call,
      r,
      swap_rate,
      cov[(i, i)].sqrt(),
      discount=swap_annuity,
    ).value()
  }
  // Endpoint configurations for the Monte Carlo grid (K0064).
  let cases : Array[(Bool, Int32, Array[Int32], TestEvolver)] = [
    (false, 4, @marketmodels.terminalMeasure(e), Pc),
    (true, n, @marketmodels.moneyMarketMeasure(e), Balland),
  ]
  for (abcd, factors, nums, kind) in cases {
    let model = f.model(e, factors, abcd~)
    let factory = @browniangenerators.MTBrownianGeneratorFactory::new(seed=42)
    let stats = f.simulate(kind.make(model, factory, nums), product)
    let means = stats.mean()
    let errors = stats.errorEstimate()
    assert_eq(means.length(), expected.length())
    for i, value in expected {
      let threshold = if i < 2 * n { 2.50 } else { 2.32 }
      @testkit.assert_golden(
        means[i],
        value,
        atol=threshold * errors[i],
        rtol=0.0,
      )
    }
  }
}

///|
test "marketmodel.cpp::testStochVolForwardsAndOptionlets" {
  let f = market_fixture()
  let product = f.multistep_forwards_and_options()
  product.finalize()
  let evolution = product.evolution_checked()
  let n = f.forwards.length()
  let curve = @yield.FlatForward::with_rate(
    @time.Date::new(2025, 1, 15),
    0.0,
    @daycounters.SimpleDayCounter::new().to_day_counter(),
  )
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(c => {
      @observe.Observable::node(c)
    },
  )
  handle.link_to(Some(curve))
  let cap_prices = []
  for i, forward in f.forwards {
    let coeff = f.vols[i]
    let process = @heston_hybrid.HestonProcess::new(
      handle,
      handle,
      @quotes.make_quote_handle(forward),
      coeff * coeff,
      1.0,
      coeff * coeff,
      coeff,
      0.0,
    )
    let engine = @vanilla_heston.AnalyticHestonEngine::with_integration(
      @equity.HestonModel::new(process),
      Gatheral,
      @integrals.FourierIntegration::gauss_laguerre(integration_order=128),
    )
    cap_prices.push(
      engine.price_vanilla_payoff(
        @payoffs.PlainVanillaPayoff::new(Call, forward),
        f.times[i],
      ) *
      f.accruals[i] *
      f.discounts[i + 1],
    )
  }
  let vol = @evolvers.SquareRootAndersen::new(
    1.0,
    1.0,
    1.0,
    1.0,
    evolution.evolution_times(),
    8,
    0.5,
    0.5,
    cut_point=1.5,
  )
  for
    (factors, nums) in [
      (1, @marketmodels.moneyMarketMeasure(evolution)),
      (n, @marketmodels.terminalMeasure(evolution)),
    ] {
    let model = f.model(evolution, factors, abcd=false)
    let evolver = @evolvers.SVDDFwdRatePc::new(
      model,
      @browniangenerators.MTBrownianGeneratorFactory::new(seed=42),
      vol,
      2,
      2,
      nums,
    )
    let stats = f.simulate(evolver, product)
    let means = stats.mean()
    let errors = stats.errorEstimate()
    for i, forward in f.forwards {
      let value = f.discounts[i] -
        f.discounts[i + 1] * (1.0 + (forward + 0.01) * f.accruals[i])
      @testkit.assert_golden(means[i], value, atol=3.5 * errors[i], rtol=0.0)
      // v1.44 uses the forward's standard error for the caplet too.
      @testkit.assert_golden(
        means[n + i],
        cap_prices[i],
        atol=4.0 * errors[i],
        rtol=0.0,
      )
    }
  }
}

///|
fn market_euler(
  model : &@marketmodels.MarketModel,
  nums : Array[Int32],
) -> @evolvers.LogNormalFwdRateEuler raise {
  @evolvers.LogNormalFwdRateEuler::new(
    model,
    @browniangenerators.MTBrownianGeneratorFactory::new(seed=42),
    nums,
  )
}

///|
fn MarketFixture::caplet_value(
  self : Self,
  rate : Int32,
  strike : Double,
  variance : Double,
) -> Double raise {
  @formulas.BlackCalculator::new(
    Call,
    strike,
    self.forwards[rate],
    variance.sqrt(),
    discount=self.discounts[rate + 1] * self.accruals[rate],
  ).value()
}

///|
fn MarketFixture::bumped_model(
  self : Self,
  model : &@marketmodels.MarketModel,
  roots : Array[@linear_algebra.Matrix],
) -> &@marketmodels.MarketModel raise {
  @models.PseudoRootFacade::new(
    roots,
    self.times,
    model.initial_rates(),
    model.displacements(),
  )
  as &@marketmodels.MarketModel
}

///|
fn pseudo_root_checks(
  f : MarketFixture,
  e : @marketmodels.EvolutionDescription,
  strike : Double,
) -> Unit raise {
  let n = f.forwards.length()
  let model = f.model(e, 3, abcd=true)
  let roots = []
  for step in 0..<n {
    roots.push(model.pseudo_root(step))
  }
  let swaption = @pathwisegreeks.SwaptionPseudoDerivative::new(model, 1, n - 1)
  let covariance = model.total_covariance(n - 1)
  let bump = 1.0e-7
  for start in 1..<(n - 1) {
    for end in (start + 1)..<n {
      let cap = @pathwisegreeks.CapPseudoDerivative::new(
        model, strike, start, end, 0.95,
      )
      let mut from_vol = 0.0
      let mut from_cov = 0.0
      for rate in start..<end {
        from_vol += f.caplet_value(
          rate,
          strike,
          cap.implied_volatility().pow(2.0) * f.times[rate],
        )
        from_cov += f.caplet_value(rate, strike, covariance[(rate, rate)])
      }
      @testkit.assert_golden(from_vol, from_cov, atol=1.0e-5, rtol=0.0)
      for step in 0..<n {
        let root = roots[step]
        let swap_gradient = swaption.volatility_derivative(step)
        let cap_prices = cap.price_derivative(step)
        let cap_vols = cap.volatility_derivative(step)
        for rate in 0..<n {
          for factor in 0..<3 {
            let index = (rate, factor)
            let old = root[index]
            root[index] = old + bump
            let up = f.bumped_model(model, roots)
            root[index] = old - bump
            let down = f.bumped_model(model, roots)
            root[index] = old
            if start == 1 && end == n - 1 {
              let num = (
                  @curvestates.swaption_implied_volatility(up, 1, n - 1) -
                  @curvestates.swaption_implied_volatility(down, 1, n - 1)
                ) /
                (2.0 * bump)
              @testkit.assert_golden(
                swap_gradient[index],
                num,
                atol=1.0e-8,
                rtol=0.0,
              )
            }
            let up_cov = up.total_covariance(n - 1)
            let down_cov = down.total_covariance(n - 1)
            let mut price_delta = 0.0
            for r in start..<end {
              price_delta += (
                  f.caplet_value(r, strike, up_cov[(r, r)]) -
                  f.caplet_value(r, strike, down_cov[(r, r)])
                ) /
                (2.0 * bump)
            }
            @testkit.assert_golden(
              cap_prices[index],
              price_delta,
              atol=1.0e-8,
              rtol=0.0,
            )
            let up_vol = @pathwisegreeks.CapPseudoDerivative::new(
              up, strike, start, end, 0.95,
            ).implied_volatility()
            let down_vol = @pathwisegreeks.CapPseudoDerivative::new(
              down, strike, start, end, 0.95,
            ).implied_volatility()
            @testkit.assert_golden(
              cap_vols[index],
              (up_vol - down_vol) / (2.0 * bump),
              atol=1.0e-4,
              rtol=0.0,
            )
          }
        }
      }
    }
  }
}

///|
fn rate_jacobian_checks(
  f : MarketFixture,
  model : &@marketmodels.MarketModel,
  nums : Array[Int32],
) -> Unit raise {
  let n = f.forwards.length()
  let h = 1.0e-6
  let e = model.evolution()
  let alive = e.first_alive_rate()
  let rates_taus = e.rate_taus()
  let bump_up = []
  let bump_down = []
  for r in 0..<n {
    let up = @linear_algebra.Matrix::new(n, 1)
    let down = @linear_algebra.Matrix::new(n, 1)
    up[(r, 0)] = h
    down[(r, 0)] = -h
    bump_up.push(up)
    bump_down.push(down)
  }
  let jacobians = []
  let all_jacobians = []
  let numerical_up = []
  let numerical_down = []
  for s in 0..<n {
    let root = model.pseudo_root(s)
    let displ = model.displacements()
    jacobians.push(
      @pathwisegreeks.RatePseudoRootJacobian::new(
        root,
        alive[s],
        nums[s],
        rates_taus,
        bump_up,
        displ,
      ),
    )
    all_jacobians.push(
      @pathwisegreeks.RatePseudoRootJacobianAllElements::new(
        root,
        alive[s],
        nums[s],
        rates_taus,
        displ,
      ),
    )
    numerical_up.push(
      @pathwisegreeks.RatePseudoRootJacobianNumerical::new(
        root,
        alive[s],
        nums[s],
        rates_taus,
        bump_up,
        displ,
      ),
    )
    numerical_down.push(
      @pathwisegreeks.RatePseudoRootJacobianNumerical::new(
        root,
        alive[s],
        nums[s],
        rates_taus,
        bump_down,
        displ,
      ),
    )
  }
  let evolver = market_euler(model, nums)
  let analytic = @linear_algebra.Matrix::new(n, n)
  let up = @linear_algebra.Matrix::new(n, n)
  let down = @linear_algebra.Matrix::new(n, n)
  let elements = []
  for _ in 0..<n {
    elements.push(@linear_algebra.Matrix::new(n, 1))
  }
  for _ in 0..<10 {
    ignore(evolver.start_new_path())
    let mut old = f.forwards
    for step in 0..<n {
      ignore(evolver.advance_step())
      let next = evolver.current_state().forward_rates().copy()
      let df = Array::makei(n + 1, i => {
        if i == 0 {
          1.0
        } else {
          1.0 / (1.0 + old[i - 1] * rates_taus[i - 1])
        }
      })
      let gaussians = evolver.brownians_this_step()
      jacobians[step].getBumps(old, df, next, gaussians, analytic)
      all_jacobians[step].getBumps(old, df, next, gaussians, elements)
      numerical_up[step].getBumps(old, df, next, gaussians, up)
      numerical_down[step].getBumps(old, df, next, gaussians, down)
      for r in 0..<n {
        for to in 0..<n {
          let index = (r, to)
          let num = (up[index] - down[index]) / (2.0 * h)
          let all = if to < alive[r] { 0.0 } else { elements[to][(r, 0)] }
          @testkit.assert_golden(
            analytic[index] / h,
            num,
            atol=50.0 * h * h,
            rtol=0.0,
          )
          @testkit.assert_golden(all, num, atol=50.0 * h * h, rtol=0.0)
        }
      }
      old = next
    }
  }
}

///|
fn MarketFixture::vega_checks(
  self : Self,
  model : &@marketmodels.MarketModel,
  nums : Array[Int32],
  product : &@marketmodels.MarketModelPathwiseMultiProduct,
  bumps : Array[Array[@linear_algebra.Matrix]],
  strikes : Array[Double],
  ranges : Array[(Int32, Int32)],
  compare_outer~ : Bool,
) -> Unit raise {
  let n = model.number_of_rates()
  let width = 1 + n + bumps[0].length()
  let values = []
  let errors = []
  let initial = self.discounts[nums[0]]
  let engine = @pathwisegreeks.PathwiseVegasAccountingEngine::new(
    market_euler(model, nums),
    product,
    model,
    bumps,
    initial,
  )
  engine.multiplePathValues(values, errors, 32767)
  if compare_outer {
    let outer = @pathwisegreeks.PathwiseVegasOuterAccountingEngine::new(
      market_euler(model, nums),
      product,
      model,
      bumps,
      initial,
    )
    let outer_values = []
    outer.multiplePathValues(outer_values, [], 32767)
    for i, value in values {
      @testkit.assert_golden(value, outer_values[i], atol=1.0e-8, rtol=0.0)
    }
  } else {
    let stats : @statistics.SequenceStatisticsInc = @statistics.GenericSequenceStatistics::new(
      dimension=n * (n + 1),
    )
    let accounting = @pathwisegreeks.PathwiseAccountingEngine::new(
      market_euler(model, nums),
      product,
      model,
      initial,
    )
    accounting.multiplePathValues(stats, 32767)
    let means = stats.mean()
    let se = stats.errorEstimate()
    for i in 0..<n {
      @testkit.assert_golden(
        values[i * width],
        means[i],
        atol=5.0 * se[i],
        rtol=0.0,
      )
      for r in 0..<n {
        let index = (i + 1) * n + r
        @testkit.assert_golden(
          values[i * width + 1 + r],
          means[index],
          atol=5.0 * se[index],
          rtol=0.0,
        )
      }
    }
  }
  let covariance = model.total_covariance(n - 1)
  let baseline = []
  for r in 0..<n {
    baseline.push(self.caplet_value(r, strikes[r], covariance[(r, r)]))
  }
  for b in 0..<bumps[0].length() {
    let variance = Array::make(n, 0.0)
    for s in 0..<n {
      let root = model.pseudo_root(s).add_checked(bumps[s][b])
      for r in s..<n {
        variance[r] += root[(r, 0)] * root[(r, 0)]
      }
    }
    for p, range in ranges {
      let (first, last) = range
      let mut target = 0.0
      for r in first..<last {
        target += self.caplet_value(r, strikes[r], variance[r]) - baseline[r]
      }
      let index = p * width + 1 + n + b
      @testkit.assert_golden(
        values[index],
        target,
        atol=(if compare_outer { 4.0 } else { 4.5 }) * errors[index],
        rtol=0.0,
      )
    }
  }
}

///|
test "marketmodel.cpp::testPathwiseVegas" {
  let f = market_fixture()
  let n = f.forwards.length()
  let e = @marketmodels.EvolutionDescription::new(f.times)
  let strike = f.forwards.fold(init=0.0, (a, b) => a + b) / n.to_double()
  pseudo_root_checks(f, e, strike)
  let model = f.model(e, 1, abcd=true)
  let nums = @marketmodels.moneyMarketMeasure(e)
  rate_jacobian_checks(f, model, nums)
  let bumps = []
  for s in 0..<n {
    let row = []
    for r = 0; r < n; r = r + 1 + n / 3 {
      for m in 0..<n {
        let bump = @linear_algebra.Matrix::new(n, 1)
        if m == s && r >= s {
          bump[(r, 0)] = 0.01
        }
        row.push(bump)
      }
    }
    bumps.push(row)
  }
  let products : Array[&@marketmodels.MarketModelPathwiseMultiProduct] = [
    @pathwisegreeks.MarketModelPathwiseMultiCaplet::new(
      f.times,
      f.accruals,
      f.payments,
      f.forwards,
    ),
    @pathwisegreeks.MarketModelPathwiseMultiDeflatedCaplet::new(
      f.times,
      f.accruals,
      f.payments,
      f.forwards,
    ),
  ]
  let singles = Array::makei(n, i => (i, i + 1))
  for product in products {
    f.vega_checks(
      model,
      nums,
      product,
      bumps,
      f.forwards,
      singles,
      compare_outer=false,
    )
  }
  let ranges = [(2, 3), (5, 6), (8, 9)]
  let cap = @pathwisegreeks.MarketModelPathwiseMultiDeflatedCap::new(
    f.times,
    f.accruals,
    f.payments,
    strike,
    ranges,
  )
  f.vega_checks(
    model,
    nums,
    cap,
    bumps,
    Array::make(n, strike),
    ranges,
    compare_outer=true,
  )
}

///|
fn market_vega_bumps(
  model : &@marketmodels.MarketModel,
  swaps : Array[@pathwisegreeks.Swaption],
  caps : Array[@pathwisegreeks.Cap],
) -> Array[Array[@linear_algebra.Matrix]] raise {
  let collection = @pathwisegreeks.VegaBumpCollection::new(
    model,
    factorwise_bumping=true,
  )
  @pathwisegreeks.OrthogonalizedBumpFinder::new(
    collection, swaps, caps, 50.0, 1.0e-6,
  ).getVegaBumps()
}

///|
fn check_market_vega_gradient(
  gradient : Array[@linear_algebra.Matrix],
  bumps : Array[Array[@linear_algebra.Matrix]],
  diagonal : Int32,
) -> Unit raise {
  for b in 0..<bumps[0].length() {
    let mut response = 0.0
    for s, g in gradient {
      for r in 0..<g.rows() {
        for f in 0..<g.columns() {
          response += g[(r, f)] * bumps[s][b][(r, f)]
        }
      }
    }
    @testkit.assert_golden(
      response,
      if b == diagonal {
        0.01
      } else {
        0.0
      },
      atol=1.0e-8,
      rtol=0.0,
    )
  }
}

///|
fn check_market_vega_estimates(
  model : &@marketmodels.MarketModel,
  product : &@marketmodels.MarketModelPathwiseMultiProduct,
  bumps : Array[Array[@linear_algebra.Matrix]],
  expected : Array[Double],
  offset : Int32,
  initial : Double,
) -> Unit raise {
  let values = []
  let errors = []
  let nums = product.suggested_numeraires()
  let engine = @pathwisegreeks.PathwiseVegasAccountingEngine::new(
    market_euler(model, nums),
    product,
    model,
    bumps,
    initial,
  )
  engine.multiplePathValues(values, errors, 32767)
  let width = 1 + model.number_of_rates() + bumps[0].length()
  for i, value in expected {
    for b in 0..<bumps[0].length() {
      let index = i * width + 1 + model.number_of_rates() + b
      let diagonal = b == i + offset
      @testkit.assert_golden(
        values[index],
        if diagonal {
          value
        } else {
          0.0
        },
        atol=(if diagonal { 4.0 } else { 3.5 }) * (errors[index] + 1.0e-6),
        rtol=0.0,
      )
    }
  }
}

///|
test "marketmodel.cpp::testPathwiseMarketVegas" {
  let f = market_fixture()
  let n = f.forwards.length()
  let cs = @curvestates.LMMCurveState::new(f.times)
  cs.set_on_forward_rates(f.forwards)
  let swap_strikes = cs.coterminal_swap_rates()
  let swap_product = @pathwisegreeks.MarketModelPathwiseCoterminalSwaptionsDeflated::new(
    f.times,
    swap_strikes,
  )
  let numerical = @pathwisegreeks.MarketModelPathwiseCoterminalSwaptionsNumericalDeflated::new(
    f.times,
    swap_strikes,
    1.0e-6,
  )
  let strike = f.forwards[0]
  let ranges = [(0, 3), (3, 6), (6, 9)]
  let cap_product = @pathwisegreeks.MarketModelPathwiseMultiDeflatedCap::new(
    f.times,
    f.accruals,
    f.payments,
    strike,
    ranges,
  )
  let swaps = Array::makei(n, i => @pathwisegreeks.Swaption::new(i, n))
  let caps = ranges.map(r => @pathwisegreeks.Cap::new(r.0, r.1, strike))
  let e = swap_product.evolution()
  let one_factor = f.model(e, 1, abcd=true)
  let bumps = market_vega_bumps(one_factor, swaps, caps)
  let swap_vegas = []
  for i, rate in swap_strikes {
    let d = @pathwisegreeks.SwaptionPseudoDerivative::new(one_factor, i, n)
    let gradient = []
    for s in 0..<n {
      gradient.push(d.volatility_derivative(s))
    }
    check_market_vega_gradient(gradient, bumps, i)
    let vol = @curvestates.swaption_implied_volatility(one_factor, i, n)
    let t = f.times[i]
    let annuity = cs.coterminal_swap_annuity(0, i) * 0.95
    swap_vegas.push(
      0.01 *
      @formulas.black_formula_vol_derivative(
        rate,
        rate,
        vol * t.sqrt(),
        t,
        discount=annuity,
      ),
    )
  }
  for i, range in ranges {
    let d = @pathwisegreeks.CapPseudoDerivative::new(
      one_factor,
      strike,
      range.0,
      range.1,
      0.95,
    )
    let gradient = []
    for s in 0..<n {
      gradient.push(d.volatility_derivative(s))
    }
    check_market_vega_gradient(gradient, bumps, n + i)
  }
  let nums = swap_product.suggested_numeraires()
  let evolver = market_euler(one_factor, nums)
  let analytical_counts = Array::make(n, 0)
  let numerical_counts = Array::make(n, 0)
  let analytical_flows = Array::makei(n, _ => {
    [@marketmodels.PathwiseCashFlow::new(0, Array::make(n + 1, 0.0))]
  })
  let numerical_flows = Array::makei(n, _ => {
    [@marketmodels.PathwiseCashFlow::new(0, Array::make(n + 1, 0.0))]
  })
  for _ in 0..<10 {
    ignore(evolver.start_new_path())
    swap_product.reset()
    numerical.reset()
    for s in 0..<n {
      ignore(evolver.advance_step())
      let state = evolver.current_state()
      let done = swap_product.next_time_step(
        state, analytical_counts, analytical_flows,
      )
      assert_eq(
        done,
        numerical.next_time_step(state, numerical_counts, numerical_flows),
      )
      assert_eq(done, s == n - 1)
      assert_eq(analytical_counts, numerical_counts)
      for i, count in analytical_counts {
        for k in 0..<count {
          for j in 0..<=n {
            @testkit.assert_golden(
              analytical_flows[i][k].amount[j],
              numerical_flows[i][k].amount[j],
              atol=1.0e-6,
              rtol=0.0,
            )
          }
        }
      }
    }
  }
  check_market_vega_estimates(
    one_factor, swap_product, bumps, swap_vegas, 0, 0.95,
  )
  let two_factor = f.model(e, 2, abcd=true)
  let cap_bumps = market_vega_bumps(two_factor, swaps, caps)
  let cap_vegas = []
  for (start, end) in ranges {
    let d = @pathwisegreeks.CapPseudoDerivative::new(
      two_factor, strike, start, end, 0.95,
    )
    let mut vega = 0.0
    for i in start..<end {
      let t = f.times[i]
      vega += @formulas.black_formula_vol_derivative(
        strike,
        f.forwards[i],
        d.implied_volatility() * t.sqrt(),
        t,
        discount=f.discounts[i + 1] * f.accruals[i],
      )
    }
    cap_vegas.push(vega * 0.01)
  }
  check_market_vega_estimates(
    two_factor, cap_product, cap_bumps, cap_vegas, n, 0.95,
  )
}
