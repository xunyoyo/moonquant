///|
priv struct Market {
  process : @equity.GeneralizedBlackScholesProcess
  foreign : @observe.Handle[&@yield.YieldTermStructure]
  fx_vol : @observe.Handle[&@equityfx.BlackVolTermStructure]
  correlation : @quotes.SimpleQuote
  expiry : @time.Date
}

///|
fn yield_curve(
  date : @time.Date,
  rate : Double,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise {
  let handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  handle.link_to(Some(@yield.FlatForward::with_rate(date, rate, dc)))
  handle
}

///|
fn vol_handle(
  curve : &@equityfx.BlackVolTermStructure,
) -> @observe.Handle[&@equityfx.BlackVolTermStructure] raise {
  let handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(vol => {
      @observe.Observable::node(vol)
    },
  )
  handle.link_to(Some(curve))
  handle
}

///|
fn market() -> Market raise {
  let today = @time.Date::new(2026, 1, 1)
  let expiry = today.add_days(365)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  @observe.Settings::set(evaluation_date=Some(today))
  {
    process: @equity.GeneralizedBlackScholesProcess::new(
      @quotes.make_quote_handle(100.0),
      yield_curve(today, 0.01, dc),
      yield_curve(today, 0.05, dc),
      vol_handle(@equityfx.BlackConstantVol::new(today, calendar, 0.2, dc)),
    ),
    foreign: yield_curve(today, 0.02, dc),
    fx_vol: vol_handle(
      @equityfx.BlackVarianceCurve::new(
        today,
        [today.add_days(180), expiry],
        [0.05, 0.1],
        dc,
      ),
    ),
    correlation: @quotes.SimpleQuote::new(Some(0.5)),
    expiry,
  }
}

///|
fn european_call_probe(
  process : @equity.GeneralizedBlackScholesProcess,
) -> ProbeEngine[@valuation.OptionArguments] {
  probe(@valuation.OptionArguments::new(), fn(args, results) raise {
    let payoff = @instruments.as_striked_type_payoff(args.payoff.unwrap()).unwrap()
    assert_true(@instruments.TypePayoff::option_type(payoff) is @valuation.Call)
    let strike = payoff.strike()
    let expiry = @valuation.Exercise::last_date(args.exercise.unwrap())
    let spot = @quotes.Quote::value(process.state_variable().get())
    let dividends = process.dividend_yield().get()
    let dividend_discount = dividends.discount(expiry)
    let discount = process.risk_free_rate().get().discount(expiry)
    let forward = spot * dividend_discount / discount
    let std_dev = process
      .black_volatility()
      .get()
      .black_variance(expiry, strike)
      .sqrt()
    let d1 = @math.ln(forward / strike) / std_dev + 0.5 * std_dev
    let normal = @distributions.CumulativeNormalDistribution::new()
    let delta = dividend_discount * normal.evaluate(d1)
    let maturity = @curvebase.TermStructure::time_from_reference(
      dividends, expiry,
    )
    results.instrument_results.set_values(
      value=spot * delta - strike * discount * normal.evaluate(d1 - std_dev),
    )
    results.greeks.set_delta(Some(delta))
    results.greeks.set_dividend_rho(Some(-maturity * spot * delta))
  })
}

///|
test "quanto engine links its adjusted dividend curve" {
  @observe.with_saved_settings(fn() raise {
    let m = market()
    let engine = @quanto.QuantoEngine::new(
      m.process,
      m.foreign,
      m.fx_vol,
      @quotes.quote_handle(m.correlation),
      fn(adjusted_process) raise {
        let adjusted_discount = @yield.YieldTermStructure::discount(
          adjusted_process.dividend_yield().get(),
          m.expiry,
        )
        let original_discount = @yield.YieldTermStructure::discount(
          m.process.dividend_yield().get(),
          m.expiry,
        )
        @base.ql_require(
          adjusted_discount != original_discount,
          "quanto dividend curve was not applied",
        )
        european_call_probe(adjusted_process)
      },
      e => e.core,
    )
    let option = @options.QuantoVanillaOption::new(
      @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0),
      @valuation.EuropeanExercise::new(m.expiry),
    )
    option.set_pricing_engine(engine)
    let value = @valuation.Instrument::npv(option)
    // At one year the adjusted dividend yield is 5%, so F = K and d1 = 0.1.
    assert_true((value - 7.577082146427274).abs() < 1.0e-10)
    assert_true((option.option.delta() - 0.5135001229824934).abs() < 1.0e-12)
    assert_true((option.qrho() - 51.35001229824934).abs() < 1.0e-10)
    assert_true((option.qvega() + 5.135001229824934).abs() < 1.0e-10)
    assert_true((option.qlambda() + 1.027000245964987).abs() < 1.0e-10)
    m.correlation.set_value(0.0)
    assert_true(@valuation.Instrument::npv(option) > value)
    assert_eq(option.qvega(), 0.0)
    engine.core.get_arguments().set_exercise(None)
    let invalid = Ok(engine.calculate()) catch { e => Err(e) }
    assert_true(invalid is Err(@base.QlError::Requirement("no exercise given")))
  })
}

///|
priv struct ProbeEngine[A] {
  core : @valuation.GenericEngine[A, @instruments.OneAssetOptionResults]
  price : (A, @instruments.OneAssetOptionResults) -> Unit raise
}

///|
impl[A] @observe.Observable for ProbeEngine[A] with fn node(self) {
  @observe.Observable::node(self.core)
}

///|
impl[A] @valuation.AbstractPricingEngine for ProbeEngine[A] with fn reset(self) {
  self.core.reset()
}

///|
impl[A] @valuation.AbstractPricingEngine for ProbeEngine[A] with fn calculate(
  self,
) raise {
  let results = self.core.get_results()
  assert_eq(results.greeks.delta, None)
  (self.price)(self.core.get_arguments(), results)
}

///|
fn[A] probe(
  arguments : A,
  price : (A, @instruments.OneAssetOptionResults) -> Unit raise,
) -> ProbeEngine[A] {
  let results = @instruments.OneAssetOptionResults::new()
  results.greeks.set_delta(Some(99.0))
  { core: @valuation.GenericEngine::new(arguments, results), price, }
}

///|
test "quanto barrier copies all terms into the underlying engine" {
  @observe.with_saved_settings(fn() raise {
    let m = market()
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let expiry = @valuation.EuropeanExercise::new(m.expiry)
    let outer = @options.QuantoBarrierOption::new(
      @instruments.DownOut,
      80.0,
      2.0,
      payoff,
      expiry,
    )
    let replacement = @options.BarrierOption::new(
      @instruments.UpIn,
      120.0,
      0.0,
      payoff,
      expiry,
    )
    let engine = @quanto.QuantoEngine::new(
      m.process,
      m.foreign,
      m.fx_vol,
      @quotes.quote_handle(m.correlation),
      _ => {
        probe(@options.BarrierOptionArguments::new(), fn(args, results) raise {
          assert_true(args.barrier_type is Some(@instruments.DownOut))
          assert_eq(args.barrier, Some(80.0))
          assert_eq(args.rebate, Some(2.0))
          replacement.setup_arguments(args)
          results.instrument_results.set_values(value=12.0)
          results.greeks.set_dividend_rho(Some(-2.0))
        })
      },
      e => e.core,
    )
    outer.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(outer), 12.0)
    assert_eq(outer.qrho(), 2.0)
    assert_eq(engine.core.get_arguments().barrier, Some(80.0))
  })
}

///|
test "forward quanto Greeks use the contract expiry when the underlying engine changes its own exercise" {
  @observe.with_saved_settings(fn() raise {
    let m = market()
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(m.expiry)
    let reset = m.expiry.sub_days(185)
    let outer = @options.QuantoForwardVanillaOption::new(
      1.1, reset, payoff, exercise,
    )
    let mut calls = 0
    let engine = @quanto.QuantoEngine::new(
      m.process,
      m.foreign,
      m.fx_vol,
      @quotes.quote_handle(m.correlation),
      _ => {
        probe(@options.ForwardOptionArguments::for_vanilla(), fn(
          args,
          results,
        ) raise {
          calls += 1
          assert_eq(args.moneyness, Some(1.1))
          assert_eq(args.reset_date, Some(reset))
          args.base_arguments.set_exercise(
            Some(@valuation.EuropeanExercise::new(reset)),
          )
          results.instrument_results.set_values(value=8.0)
          results.greeks.set_vega(Some(3.0))
          results.greeks.set_dividend_rho(Some(2.0))
        })
      },
      e => e.core,
    )
    outer.set_pricing_engine(engine)
    assert_eq(@valuation.Instrument::npv(outer), 8.0)
    assert_true((outer.qlambda() - 0.04).abs() < 1.0e-12)
    assert_true((outer.option.option.vega() - 3.1).abs() < 1.0e-12)
    let arguments = engine.core.get_arguments()
    assert_eq(
      @valuation.Exercise::last_date(arguments.base_arguments.exercise.unwrap()),
      m.expiry,
    )
    let invalid = @options.ForwardVanillaOption::new(
      0.0, reset, payoff, exercise,
    )
    invalid.setup_arguments(arguments)
    let direct = Ok(engine.calculate()) catch { e => Err(e) }
    let via_trait = Ok(@valuation.AbstractPricingEngine::calculate(engine)) catch {
      e => Err(e)
    }
    assert_true(
      direct
      is Err(@base.QlError::Requirement("negative or zero moneyness given")),
    )
    assert_true(
      via_trait
      is Err(@base.QlError::Requirement("negative or zero moneyness given")),
    )
    assert_eq(calls, 1)
  })
}
