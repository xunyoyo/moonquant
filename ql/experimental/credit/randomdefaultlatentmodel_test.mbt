// Ported from QuantLib v1.44 test-suite/cdo.cpp.
// Ported from QuantLib v1.44 test-suite/nthtodefault.cpp.
// Ported from QuantLib v1.44 ql/experimental/credit/randomdefaultlatentmodel.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters
// Copyright (C) 2009, 2014 Jose Aparicio

///|
fn hw_schedule() -> @schedules.Schedule raise @base.QlError {
  @schedules.MakeSchedule::new()
  .from(@time.Date::new(2006, 9, 1))
  .to(@time.Date::new(2011, 9, 1))
  .with_tenor(@time.Period::new(3, Months))
  .with_calendar(
    @time.Calendar::new(implementation=Some(@calendars.TARGET::new())),
  )
  .build()
}

///|
fn hw_discount_curve(
  asof : @time.Date,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
    asof,
    0.05,
    day_counter,
    compounding=Continuous,
  )
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  handle
}

///|
fn hw_default_curve(
  asof : @time.Date,
  day_counter : @time.DayCounter,
) -> @observe.Handle[&@credit_ts.DefaultProbabilityTermStructure] raise @base.QlError {
  let curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
    asof,
    Value(0.01),
    day_counter,
  )
  let handle = @observe.Handle::new(@observe.Observable::node)
  handle.link_to(Some(curve))
  handle
}

///|
test "randomdefaultlatentmodel::publicRoot" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    @observe.Settings::set(evaluation_date=Some(asof))
    let curve = hw_default_curve(
      asof,
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    let root = @credit.RandomDefaultRoot::new(curve, 0.01)
    let value = @credit.RandomDefaultRoot::value(root, 365.0)
    assert_true((value - (1.0 - @core_math.exp(-0.01) - 0.01)).abs() < 1.0e-12)
    let relinked : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
      asof.sub_days(365),
      Value(0.02),
      @daycounters.Actual365Fixed::new().to_day_counter(),
    )
    curve.link_to(Some(relinked))
    @testkit.assert_close_fraction(
      root.value(365.0),
      1.0 - @core_math.exp(-0.04) - 0.01,
      1.0e-12,
    )
  })
}

///|
// The source divides by the reference only and uses a strict disjunction.
fn check_hw_spread(
  actual : Double,
  expected : Double,
  absolute : Double,
  relative : Double,
  case : String,
) -> Unit raise {
  let difference = (actual - expected).abs()
  assert_true(
    (difference / expected).abs() < relative || difference < absolute,
    msg="\{case}: \{actual} vs. \{expected} bp (\{relative} relative or \{absolute} bp)",
  )
}

///|
fn[P : @experimental_math.LatentCopula] hw_cdo_pool_models(
  copula : @credit.ConstantLossLatentmodel[P],
) -> Array[(&@credit.DefaultLossModel, Double, Double)] raise @base.QlError {
  let inhomogeneous : &@credit.DefaultLossModel = @credit.InhomogeneousPoolLossModel::new(
    copula,
    200,
    maximum=5.0,
    minimum=-5.0,
    n_steps=15,
  )
  let homogeneous : &@credit.DefaultLossModel = @credit.HomogeneousPoolLossModel::new(
    copula,
    200,
    maximum=5.0,
    minimum=-5.0,
    n_steps=15,
  )
  let random : &@credit.DefaultLossModel = @credit.RandomDefaultLM::new_constant_loss(
    copula, 5000,
  )
  [(inhomogeneous, 1.0, 0.04), (homogeneous, 1.0, 0.04), (random, 1.0, 0.07)]
}

///|
fn hw_cdo_case(dataset : Int32) -> Unit raise {
  @testkit.with_saved_settings(fn() raise {
    let rows = [
      (0.1, -1, -1, [2279.0, 450.0, 89.0, 1.0]),
      (0.3, -1, -1, [1487.0, 472.0, 203.0, 7.0]),
      (0.3, -1, 5, [1766.0, 420.0, 161.0, 6.0]),
      (0.3, 5, -1, [1444.0, 408.0, 171.0, 10.0]),
      (0.3, 5, 5, [1713.0, 359.0, 136.0, 9.0]),
    ]
    let (correlation, nm, nz, spreads) = rows[dataset]
    let asof = @time.Date::new(2006, 8, 31)
    @observe.Settings::set(evaluation_date=Some(asof))
    let schedule = hw_schedule()
    let day_counter = @daycounters.Actual360::new().to_day_counter()
    let discount = hw_discount_curve(asof, day_counter)
    let curve = hw_default_curve(
      asof,
      @daycounters.ActualActual::new(ISDA).to_day_counter(),
    )
    let names = Array::makei(100, i => "issuer-\{i}")
    let notionals = Array::make(100, 100.0)
    let recoveries = Array::make(100, 0.4)
    let pool = @credit.Pool::new()
    let currency = @currencies.eur_currency()
    let issuer_key = @credit.NorthAmericaCorpDefaultKey::new(
      currency,
      SecDom,
      grace_failure_to_pay=@time.Period::new(0, Weeks),
      amount_failure=10.0,
    ).as_default_prob_key()
    let contract_key = @credit.NorthAmericaCorpDefaultKey::new(
      currency,
      SecDom,
      grace_failure_to_pay=@time.Period::new(0, Weeks),
      amount_failure=1.0,
    ).as_default_prob_key()
    for name in names {
      pool.add(
        name,
        @credit.Issuer::new(probabilities=[(issuer_key, curve)]),
        contract_trigger=contract_key,
      )
    }
    let correlation_handle = @quotes.make_quote_handle(correlation)
    let models = if nm == -1 && nz == -1 {
      let copula = @credit.ConstantLossLatentmodel::from_market_factor(
        correlation_handle,
        recoveries,
        GaussianQuadrature,
        100,
        @experimental_math.GaussianCopulaPolicy::new(),
      )
      let models = hw_cdo_pool_models(copula)
      let lhp : &@credit.DefaultLossModel = @credit.GaussianLHPLossModel::with_correlation_quote(
        correlation_handle, recoveries,
      )
      models.push((lhp, 10.0, 0.5))
      models
    } else if (nm == -1 || nm > 0) && (nz == -1 || nz > 0) {
      let orders = [
        if nm == -1 {
          45
        } else {
          nm
        },
        if nz == -1 {
          45
        } else {
          nz
        },
      ]
      let copula = @credit.ConstantLossLatentmodel::from_market_factor(
        correlation_handle,
        recoveries,
        GaussianQuadrature,
        100,
        @experimental_math.TCopulaPolicy::new(init_traits={ t_orders: orders, }),
      )
      hw_cdo_pool_models(copula)
    } else {
      return
    }
    let attachment = [0.0, 0.03, 0.06, 0.10]
    let detachment = [0.03, 0.06, 0.10, 1.0]
    assert_eq(attachment.length(), detachment.length())
    assert_eq(attachment.length(), spreads.length())
    let midpoint : &@credit.SyntheticCDOEngine = @credit.MidPointCDOEngine::new(
      discount,
    )
    let integral : &@credit.SyntheticCDOEngine = @credit.IntegralCDOEngine::new(
      discount,
    )
    for j in 0..<attachment.length() {
      let basket = @credit.Basket::new(
        asof,
        names,
        notionals,
        pool,
        attachment_ratio=attachment[j],
        detachment_ratio=detachment[j],
      )
      let cdo = @credit.SyntheticCDO::new(
        basket,
        Seller,
        schedule,
        0.0,
        0.02,
        day_counter,
        Following,
      )
      for model_index, (model, absolute, relative) in models {
        basket.setLossModel(Some(model))
        cdo.set_pricing_engine(midpoint)
        check_hw_spread(
          cdo.fairPremium() * 1.0e4,
          spreads[j],
          absolute,
          relative,
          "CDO row \{dataset}, tranche \{j}, model \{model_index}, midpoint",
        )
        cdo.set_pricing_engine(integral)
        check_hw_spread(
          cdo.fairPremium() * 1.0e4,
          spreads[j],
          absolute,
          relative,
          "CDO row \{dataset}, tranche \{j}, model \{model_index}, integral",
        )
      }
    }
  })
}

///|
test "cdo.cpp::testHW" {
  hw_cdo_case(0)
}

///|
test "cdo.cpp::testHW/dataSetTwo" {
  hw_cdo_case(1)
}

///|
test "cdo.cpp::testHW/dataSetThree" {
  hw_cdo_case(2)
}

///|
test "cdo.cpp::testHW/dataSetFour" {
  hw_cdo_case(3)
}

///|
test "cdo.cpp::testHW/dataSetFive" {
  hw_cdo_case(4)
}

///|
fn hw_ntd_fixture() -> (@credit.Basket, Array[@credit.NthToDefault]) raise {
  let asof = @time.Date::new(2006, 8, 31)
  @observe.Settings::set(evaluation_date=Some(asof))
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  let discount = hw_discount_curve(asof, day_counter)
  let engine : &@credit.NthToDefaultEngine = @credit.IntegralNtdEngine::new(
    @time.Period::new(1, Weeks),
    discount,
  )
  let pool = @credit.Pool::new()
  let names = Array::makei(10, i => "Name\{i}")
  let key = @credit.NorthAmericaCorpDefaultKey::new(
    @currencies.eur_currency(),
    SecDom,
    grace_failure_to_pay=@time.Period::new(0, Weeks),
    amount_failure=1.0,
  ).as_default_prob_key()
  for name in names {
    let curve = hw_default_curve(asof, day_counter)
    pool.add(
      name,
      @credit.Issuer::new(probabilities=[(key, curve)]),
      contract_trigger=key,
    )
  }
  let basket = @credit.Basket::new(
    asof,
    names,
    Array::make(10, 100.0 / 10.0),
    pool,
  )
  let schedule = hw_schedule()
  let premium_day_counter = @daycounters.Actual360::new().to_day_counter()
  let contracts = []
  for rank in 1..<=10 {
    let contract = @credit.NthToDefault::new(
      basket,
      rank,
      Seller,
      schedule,
      0.0,
      0.02,
      premium_day_counter,
      100.0 * 10.0,
      true,
    )
    contract.set_pricing_engine(engine)
    contracts.push(contract)
  }
  (basket, contracts)
}

///|
test "nthtodefault.cpp::testGauss" {
  @testkit.with_saved_settings(fn() raise {
    let rows = [
      (1, [603.0, 440.0, 293.0]),
      (2, [98.0, 139.0, 137.0]),
      (3, [12.0, 53.0, 79.0]),
      (4, [1.0, 21.0, 49.0]),
      (5, [0.0, 8.0, 31.0]),
      (6, [0.0, 3.0, 19.0]),
      (7, [0.0, 1.0, 12.0]),
      (8, [0.0, 0.0, 7.0]),
      (9, [0.0, 0.0, 3.0]),
      (10, [0.0, 0.0, 1.0]),
    ]
    let correlations = [0.0, 0.3, 0.6]
    let (basket, contracts) = hw_ntd_fixture()
    assert_eq(rows.length(), contracts.length())
    assert_eq(correlations.length(), 3)
    let quote = @quotes.SimpleQuote::new(Some(0.0))
    let model : &@credit.DefaultLossModel = @credit.ConstantLossModel::from_market_factor(
      @quotes.quote_handle(quote),
      Array::make(10, 0.4),
      GaussianQuadrature,
      10,
      @experimental_math.GaussianCopulaPolicy::new(),
    )
    basket.setLossModel(Some(model))
    for j, correlation in correlations {
      quote.set_value(correlation)
      for i, contract in contracts {
        let (rank, spreads) = rows[i]
        assert_eq(contract.rank(), rank)
        check_hw_spread(
          contract.fairPremium() * 1.0e4,
          spreads[j],
          1.0,
          0.015,
          "Gaussian NTD correlation \{correlation}, rank \{rank}",
        )
      }
    }
  })
}

///|
test "nthtodefault.cpp::testStudent" {
  @testkit.with_saved_settings(fn() raise {
    let rows = [
      (1, [440.0, 419.0, 474.0, 455.0]),
      (2, [139.0, 127.0, 127.0, 116.0]),
      (3, [53.0, 51.0, 44.0, 44.0]),
      (4, [21.0, 24.0, 18.0, 22.0]),
      (5, [8.0, 13.0, 7.0, 13.0]),
      (6, [3.0, 8.0, 3.0, 8.0]),
      (7, [1.0, 5.0, 1.0, 5.0]),
      (8, [0.0, 3.0, 0.0, 4.0]),
      (9, [0.0, 2.0, 0.0, 2.0]),
      (10, [0.0, 1.0, 0.0, 1.0]),
    ]
    let (basket, contracts) = hw_ntd_fixture()
    assert_eq(rows.length(), contracts.length())
    let quote = @quotes.SimpleQuote::new(Some(0.0))
    let model : &@credit.DefaultLossModel = @credit.ConstantLossModel::from_market_factor(
      @quotes.quote_handle(quote),
      Array::make(10, 0.4),
      GaussianQuadrature,
      10,
      @experimental_math.TCopulaPolicy::new(init_traits={ t_orders: [5, 5], }),
    )
    basket.setLossModel(Some(model))
    quote.set_value(0.3)
    for i, contract in contracts {
      let (rank, spreads) = rows[i]
      assert_eq(contract.rank(), rank)
      check_hw_spread(
        contract.fairPremium() * 1.0e4,
        spreads[3],
        1.0,
        0.017,
        "Student NTD rank \{rank}",
      )
    }
  })
}

///|
fn random_lm_fixture(
  asof : @time.Date,
  hazards : ArrayView[Double],
  reference_date~ : @time.Date = asof,
  first_defaulted~ : Bool = false,
) -> (@credit.Basket, @credit.GaussianDefProbLM) raise @base.QlError {
  @observe.Settings::set(evaluation_date=Some(asof))
  let pool = @credit.Pool::new()
  let currency = @currencies.eur_currency()
  let key = @credit.DefaultProbKey::new(
    [@credit.DefaultType::new(default_type=Bankruptcy)],
    currency,
    SnrFor,
  )
  let names = Array::makei(hazards.length(), index => "issuer-\{index}")
  let day_counter = @daycounters.Actual365Fixed::new().to_day_counter()
  for index, hazard in hazards {
    let curve : &@credit_ts.DefaultProbabilityTermStructure = @credit_ts.FlatHazardRate::with_reference_date(
      reference_date,
      Value(hazard),
      day_counter,
    )
    let handle = @observe.Handle::new(@observe.Observable::node)
    handle.link_to(Some(curve))
    let events = if first_defaulted && index == 0 {
      let event : &@credit.DefaultEventBehavior = @credit.BankruptcyEvent::with_recovery_rate(
        asof.sub_days(1),
        currency,
        SnrFor,
        asof,
        0.4,
      )
      @credit.DefaultEventSet::new(events=[event])
    } else {
      @credit.DefaultEventSet::new()
    }
    pool.add(
      names[index],
      @credit.Issuer::new(probabilities=[(key, handle)], events~),
      contract_trigger=key,
    )
  }
  let basket = @credit.Basket::new(
    asof.sub_days(2),
    names,
    Array::make(names.length(), 100.0),
    pool,
  )
  let latent = @credit.DefaultLatentModel::new_gaussian(
    Array::makei(names.length(), _ => [0.0]),
    GaussianQuadrature,
  )
  (basket, latent)
}

///|
fn random_lm_require_error(
  run : () -> Unit raise @base.QlError,
  message : String,
) -> Unit raise {
  let result = Ok(run()) catch { error => Err(error) }
  match result {
    Err(error) =>
      assert_true(error.message().contains(message), msg=error.message())
    Ok(_) => fail("Expected QlError containing \{message}")
  }
}

///|
test "RandomDefaultLM inverts beyond the screening horizon in curve days" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let (basket, latent) = random_lm_fixture(
      asof,
      [0.06],
      reference_date=asof.sub_days(365),
    )
    let model = @credit.RandomDefaultLM::new(latent, [], 1)
    basket.setLossModel(Some(model))
    assert_eq(basket.probAtLeastNEvents(1, asof.add_days(1825)), 0.0)
    assert_eq(basket.probAtLeastNEvents(1, asof.add_days(4050)), 0.0)
    assert_eq(basket.probAtLeastNEvents(1, asof.add_days(4300)), 1.0)
  })
}

///|
test "RandomDefaultLM counts same-day defaults and attributes their date once" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let (basket, latent) = random_lm_fixture(asof, [0.2, 0.2])
    let model = @credit.RandomDefaultLM::new(latent, [], 1)
    basket.setLossModel(Some(model))
    let date = asof.add_days(1825)
    assert_eq(basket.probAtLeastNEvents(2, date), 1.0)
    assert_eq(basket.probsBeingNthEvent(1, date), [1.0, 0.0])
    assert_eq(basket.probsBeingNthEvent(2, date), [0.0, 0.0])
    random_lm_require_error(
      () => ignore(basket.probOverLoss(date, 0.5)),
      "probOverLoss Not implemented for this model.",
    )
  })
}

///|
test "RandomDefaultLM reports rank overruns and preserves initial histogram key" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let (basket, latent) = random_lm_fixture(asof, [0.0])
    let model = @credit.RandomDefaultLM::new(latent, [], 2)
    basket.setLossModel(Some(model))
    let date = asof.add_days(365)
    let distribution = basket.lossDistribution(asof)
    assert_eq(distribution.get(0.0), Some(0.0))
    random_lm_require_error(
      () => ignore(model.percentileAndInterval(date, 0.0)),
      "lower bound",
    )
    random_lm_require_error(
      () => ignore(model.percentileAndInterval(date, 0.75)),
      "upper bound",
    )
    random_lm_require_error(
      () => ignore(basket.percentile(date, 0.75)),
      "upper bound",
    )
    let tail_model = @credit.RandomDefaultLM::new(latent, [], 100)
    basket.setLossModel(Some(tail_model))
    random_lm_require_error(
      () => ignore(basket.expectedShortfall(date, 0.995)),
      "expectedShortfall",
    )
  })
}

///|
test "RandomDefaultLM propagates empty and single-sample statistics errors" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let date = asof.add_days(365)
    let (basket, latent) = random_lm_fixture(asof, [0.0])
    let model = @credit.RandomDefaultLM::new(latent, [], 1)
    basket.setLossModel(Some(model))
    random_lm_require_error(
      () => ignore(basket.expectedTrancheLoss(date)),
      "sample",
    )
    random_lm_require_error(
      () => ignore(model.expectedTrancheLossInterval(date, 0.95)),
      "sample",
    )
    random_lm_require_error(
      () => ignore(basket.splitVaRLevel(date, 1.0)),
      "sample",
    )
    let (basket, latent) = random_lm_fixture(asof, [2.0])
    basket.setLossModel(Some(@credit.RandomDefaultLM::new(latent, [], 1)))
    random_lm_require_error(
      () => ignore(basket.splitVaRLevel(date, 1.0)),
      "sample",
    )
  })
}

///|
test "RandomDefaultLM reports VaR allocation outside the live-name array" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let (basket, latent) = random_lm_fixture(
      asof,
      [0.0, 2.0],
      first_defaulted=true,
    )
    basket.setLossModel(
      Some(@credit.RandomDefaultLM::new(latent, [0.4, 0.4], 2)),
    )
    assert_eq(basket.remainingSize(), 1)
    random_lm_require_error(
      () => ignore(basket.splitVaRLevel(asof.add_days(365), 1.0)),
      "splitVaRAndError allocation",
    )
  })
}

///|
fn random_lm_mt(
  dimension : Int32,
  seed : UInt64,
) -> &@randomnumbers.UniformRsg raise {
  @randomnumbers.RandomSequenceGenerator::from_seed(dimension, seed~)
}

///|
test "RandomDefaultLM accepts a seeded sequence generator with either constructor" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let date = asof.add_days(1825)
    let (basket, latent) = random_lm_fixture(asof, [0.2])
    basket.setLossModel(Some(@credit.RandomDefaultLM::new(latent, [], 1)))
    assert_eq(basket.probAtLeastNEvents(1, date), 1.0)
    basket.setLossModel(
      Some(
        @credit.RandomDefaultLM::new(
          latent,
          [],
          1,
          seed=42UL,
          make_sequence_generator=random_lm_mt,
        ),
      ),
    )
    assert_eq(basket.probAtLeastNEvents(1, date), 0.0)
    let constant = @credit.ConstantLossLatentmodel::new(
      [[0.0]],
      [0.0],
      GaussianQuadrature,
      @experimental_math.GaussianCopulaPolicy::new(),
    )
    basket.setLossModel(
      Some(
        @credit.RandomDefaultLM::new_constant_loss(
          constant,
          1,
          seed=42UL,
          make_sequence_generator=random_lm_mt,
        ),
      ),
    )
    assert_eq(basket.probAtLeastNEvents(1, date), 0.0)
  })
}

///|
struct RandomLmTestModel {
  base : @credit.RandomLMBase
  mut calls : Int32
  mut samples : Int32
}

///|
impl @observe.Observable for RandomLmTestModel with fn node(self) {
  self.base.loss_base.node()
}

///|
impl @observe.LazyObjectBehavior for RandomLmTestModel with fn base(self) {
  self.base.lazy_base
}

///|
impl @observe.LazyObjectBehavior for RandomLmTestModel with fn perform_calculations(
  self,
) raise {
  @credit.RandomLM::calculate_random_lm(self)
}

///|
impl @credit.DefaultLossModel for RandomLmTestModel with fn default_loss_model_base(
  self,
) {
  self.base.loss_base
}

///|
impl @credit.DefaultLossModel for RandomLmTestModel with fn reset_model(self) raise @base.QlError {
  self.base.lazy_base.update()
}

///|
impl @credit.DefaultLossModel for RandomLmTestModel with fn expectedTrancheLoss(
  self,
  date,
) raise @base.QlError {
  @credit.RandomLM::random_lm_expected_tranche_loss(self, date)
}

///|
impl @credit.RandomLM for RandomLmTestModel with fn random_lm_base(self) {
  self.base
}

///|
impl @credit.RandomLM for RandomLmTestModel with fn init_dates(self) raise @base.QlError {
  self.calls += 1
  self.samples = 0
}

///|
impl @credit.RandomLM for RandomLmTestModel with fn next_sample(self, _) raise @base.QlError {
  let recovery_rate = if self.samples == 0 { 0.0 } else { 0.5 }
  self.base.add_simulation([
    @credit.RandomDefaultEvent::new(0, 2, recovery_rate~),
  ])
  self.samples += 1
}

///|
impl @credit.RandomLM for RandomLmTestModel with fn event_recovery(_, event) {
  event.recovery_rate.unwrap_or(0.0)
}

///|
test "RandomLM shares lazy simulation and loss statistics with a downstream model" {
  @testkit.with_saved_settings(fn() raise {
    let asof = @time.Date::new(2006, 8, 31)
    let date = asof.add_days(4)
    let (basket, latent) = random_lm_fixture(asof, [0.0])
    let model = {
      base: @credit.RandomLMBase::new(latent, 1, 1, [], 2),
      calls: 0,
      samples: 0,
    }
    let random : &@credit.RandomLM = model
    basket.setLossModel(Some(random))
    assert_eq(basket.expectedTrancheLoss(date), 75.0)
    assert_eq(@credit.RandomLM::get_sim(random, 0).length(), 1)
    assert_eq(basket.expectedTrancheLoss(date), 75.0)
    assert_eq(model.calls, 1)
    @observe.LazyObjectBehavior::freeze(random)
    @observe.Settings::set(evaluation_date=Some(asof.add_days(1)))
    assert_eq(basket.expectedTrancheLoss(date), 75.0)
    assert_eq(model.calls, 1)
    @observe.LazyObjectBehavior::recalculate(random)
    assert_eq(model.calls, 2)
    @observe.LazyObjectBehavior::unfreeze(random)
    assert_eq(basket.expectedTrancheLoss(date), 75.0)
    assert_eq(model.calls, 2)
  })
}
