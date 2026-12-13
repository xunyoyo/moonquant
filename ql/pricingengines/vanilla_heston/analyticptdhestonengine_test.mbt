///|
fn ptd_test_parameter(values : (Double, Double)) -> @models.Parameter raise {
  let parameter = @models.ParameterLike::parameter(
    @models.PiecewiseConstantParameter::new([0.5]),
  )
  parameter.set_param(0, values.0)
  parameter.set_param(1, values.1)
  parameter
}

///|
fn ptd_test_model(
  today : @time.Date,
  spot : @observe.Handle[&@quotes.Quote],
  sigma : (Double, Double),
  last_model_time~ : Double = 2.0,
) -> @equity.PiecewiseTimeDependentHestonModel raise {
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let risk_free : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  let dividend : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  risk_free.link_to(Some(@yield.FlatForward::with_rate(today, 0.05, dc)))
  dividend.link_to(Some(@yield.FlatForward::with_rate(today, 0.02, dc)))
  @equity.PiecewiseTimeDependentHestonModel::new(
    risk_free,
    dividend,
    spot,
    0.04,
    ptd_test_parameter((0.04, 0.04)),
    ptd_test_parameter((1.5, 1.5)),
    ptd_test_parameter(sigma),
    ptd_test_parameter((-0.7, -0.7)),
    @lattice.TimeGrid::from_iter([0.5, last_model_time].iter()),
  )
}

///|
test "AnalyticPTDHestonEngine prices a piecewise model across a clipped interval" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let quote = @quotes.SimpleQuote::new(Some(100.0))
    let model = ptd_test_model(today, @quotes.quote_handle(quote), (0.3, 0.6))
    let gatheral = @vanilla_heston.AnalyticPTDHestonEngine::new(
      model,
      integration_order=64,
    )
    let lobatto = @vanilla_heston.AnalyticPTDHestonEngine::with_tolerance(
      model, 1.0e-8, 4096,
    )
    let ap = @vanilla_heston.AnalyticPTDHestonEngine::with_integration(
      model,
      @vanilla_heston.PTDHestonComplexLogFormula::AndersenPiterbarg,
      @integrals.FourierIntegration::gauss_lobatto(
        1.0e-10,
        @base.null(),
        max_evaluations=4096,
      ),
    )
    let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
    let call = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 105.0),
      exercise,
    )
    let put = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Put, 105.0),
      exercise,
    )
    call.set_pricing_engine(gatheral)
    let call_value = @valuation.Instrument::npv(call)
    assert_eq(gatheral.number_of_evaluations(), 128)
    let parity = 100.0 * @core_math.exp(-0.02) - 105.0 * @core_math.exp(-0.05)
    put.set_pricing_engine(gatheral)
    let put_value = @valuation.Instrument::npv(put)
    assert_true((call_value - put_value - parity).abs() < 1.0e-7)
    assert_eq(gatheral.number_of_evaluations(), 128)
    call.set_pricing_engine(lobatto)
    assert_true((@valuation.Instrument::npv(call) - call_value).abs() < 1.0e-7)
    call.set_pricing_engine(ap)
    assert_true((@valuation.Instrument::npv(call) - call_value).abs() < 1.0e-7)
    put.set_pricing_engine(ap)
    assert_true((@valuation.Instrument::npv(put) - put_value).abs() < 1.0e-7)
    quote.set_value(110.0)
    assert_true(@valuation.Instrument::npv(call) > call_value)
  })
}

///|
test "AnalyticPTDHestonEngine matches the constant model characteristic function" {
  let model = ptd_test_model(
    @time.Date::new(2025, 1, 1),
    @quotes.make_quote_handle(100.0),
    (0.3, 0.3),
  )
  let engine = @vanilla_heston.AnalyticPTDHestonEngine::new(model)
  let constant = @equity.HestonModel::new(
    @heston.HestonProcess::new(
      model.risk_free_rate(),
      model.dividend_yield(),
      @quotes.make_quote_handle(100.0),
      0.04,
      1.5,
      0.04,
      0.3,
      -0.7,
    ),
  )
  let reference = @vanilla_heston.AnalyticHestonEngine::new(constant)
  let z = @complex.Complex::new(1.7, imag=-0.5)
  for term in [0.0, 0.25, 0.5, 1.0, 2.0] {
    assert_true(
      (engine.ln_chf(z, term) - reference.ln_chf(z, term)).abs() < 1.0e-12,
    )
    assert_true((engine.chf(z, term) - reference.chf(z, term)).abs() < 1.0e-12)
  }
  let past_grid = Ok(engine.lnChF(z, 2.0 + 4.0 * @base.QL_EPSILON)) catch {
    error => Err(error)
  }
  assert_true(past_grid is Err(@base.Requirement(_)))
}

///|
test "AnalyticPTDHestonEngine preserves formula-specific maturity checks" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2025, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let model = ptd_test_model(
      today,
      @quotes.make_quote_handle(100.0),
      (0.3, 0.5),
      last_model_time=1.0 - 4.0 * @base.QL_EPSILON,
    )
    let gatheral = @vanilla_heston.AnalyticPTDHestonEngine::new(
      model,
      integration_order=64,
    )
    let ap = @vanilla_heston.AnalyticPTDHestonEngine::with_integration(
      model,
      @vanilla_heston.PTDHestonComplexLogFormula::AndersenPiterbarg,
      @integrals.FourierIntegration::gauss_laguerre(integration_order=64),
    )
    let maturity = today.add_days(365)
    let option = @instruments.OneAssetOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(maturity),
    )
    option.set_pricing_engine(gatheral)
    assert_true(@valuation.Instrument::npv(option) > 0.0)
    assert_eq(gatheral.numberOfEvaluations(), 128)
    option.set_pricing_engine(ap)
    let past_grid = Ok(@valuation.Instrument::npv(option)) catch {
      error => Err(error)
    }
    assert_true(past_grid is Err(@base.Requirement(_)))
    assert_eq(ap.number_of_evaluations(), 0)
  })
}
