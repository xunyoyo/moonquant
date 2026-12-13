///|
fn mtm_discount_handle(
  today : @time.Date,
  rate : Double,
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  mtm_discount_quote_handle(today, @quotes.make_quote_handle(rate), dc)
}

///|
fn mtm_discount_quote_handle(
  today : @time.Date,
  rate : @observe.Handle[&@quotes.Quote],
  dc : @time.DayCounter,
) -> @observe.Handle[&@yield.YieldTermStructure] raise @base.QlError {
  let curve : &@yield.YieldTermStructure = @yield.FlatForward::new(
    today,
    rate,
    day_counter=dc,
  )
  let handle = @observe.Handle::new(link => @observe.Observable::node(link))
  handle.link_to(Some(curve))
  handle
}

///|
fn[T] check_market_subscription(
  handle : @observe.Handle[T],
  view : @fx.MtMMarketDataHandle[T],
  market : (@quotes.SimpleQuote) -> T raise,
  value : (T) -> Double raise,
) -> Unit raise {
  let first_quote = @quotes.SimpleQuote::new(Some(0.02))
  let next_quote = @quotes.SimpleQuote::new(Some(0.03))
  let first = market(first_quote)
  let next = market(next_quote)
  let cached = @observe.LazyObject::new(fn() raise {
    if view.empty() {
      None
    } else {
      Some(value(view.get()))
    }
  })
  let observer = @observe.Observable::node(cached)
  view.register_observer(observer)
  let downstream = @observe.LazyObject::new(fn() raise { cached.get() })
  @observe.Observable::node(downstream).register_with(observer)
  fn check(expected : Double?, count : UInt64) -> Unit raise {
    assert_eq(downstream.get(), expected)
    assert_eq(cached.get(), expected)
    assert_eq(cached.calculation_count(), count)
    assert_eq(downstream.calculation_count(), count)
  }
  check(None, 1UL)
  handle.link_to(Some(first))
  check(Some(value(first)), 2UL)
  handle.link_to(Some(next))
  check(Some(value(next)), 3UL)
  first_quote.set_value(0.04)
  check(Some(value(next)), 3UL)
  next_quote.set_value(0.05)
  check(Some(value(next)), 4UL)
  handle.link_to(Some(next), register_as_observer=false)
  let last_value = Some(value(next))
  check(last_value, 5UL)
  next_quote.set_value(0.06)
  check(last_value, 5UL)
  handle.reset()
  check(None, 6UL)
  assert_eq(view.unregister_observer(observer), 1)
  handle.link_to(Some(first))
  check(None, 6UL)
  assert_eq(value(view.get()), value(first))
}

///|
test "MtM market inspectors let downstream caches observe the shared link" {
  let domestic = @observe.Handle::new(link => @observe.Observable::node(link))
  let foreign = @observe.Handle::new(link => @observe.Observable::node(link))
  let spot = @observe.Handle::new(link => @observe.Observable::node(link))
  let engine = @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
    @currencies.usd_currency(),
    domestic,
    @currencies.eur_currency(),
    foreign,
    spot,
  )
  let today = @time.Date::new(2026, 1, 5)
  let maturity = today.add_days(365)
  let dc = @daycounters.Actual365Fixed::new().to_day_counter()
  fn curve(quote : @quotes.SimpleQuote) -> &@yield.YieldTermStructure raise {
    @yield.FlatForward::new(today, @quotes.quote_handle(quote), day_counter=dc)
  }
  fn discount(curve : &@yield.YieldTermStructure) -> Double raise {
    curve.discount(maturity)
  }
  check_market_subscription(
    domestic,
    engine.domestic_ccy_discount_curve(),
    curve,
    discount,
  )
  check_market_subscription(
    foreign,
    engine.foreign_ccy_discount_curve(),
    curve,
    discount,
  )
  check_market_subscription(spot, engine.spot_fx(), quote => quote, quote => {
    quote.value()
  })
}

///|
test "MtM discounting converts both reset orientations and reprices on each market quote change" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let start = today.add_days(20)
    let maturity = start.add_days(365)
    let valuation_date = today.add_days(10)
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let schedule = @schedules.Schedule::from_dates([start, maturity], calendar~)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let domestic = @currencies.usd_currency()
    let foreign = @currencies.eur_currency()
    let domestic_rate = @quotes.SimpleQuote::new(Some(0.05))
    let foreign_rate = @quotes.SimpleQuote::new(Some(0.02))
    let domestic_curve = mtm_discount_quote_handle(
      today,
      @quotes.quote_handle(domestic_rate),
      dc,
    )
    let foreign_curve = mtm_discount_quote_handle(
      today,
      @quotes.quote_handle(foreign_rate),
      dc,
    )
    let forwarding = mtm_discount_handle(today, 0.0, dc)
    let index = @indexes.IborIndex::new(
      "MtM engine test index",
      @time.Period::new(1, @time.Years),
      0,
      domestic,
      calendar,
      @time.Unadjusted,
      false,
      dc,
      forwarding~,
    )
    let quote = @quotes.SimpleQuote::new(Some(1.0))
    let spot_fx = @quotes.quote_handle(quote)
    let tolerance = 1.0e-12
    for reset_domestic in [true, false] {
      let explicit_spot_settlement = if reset_domestic {
        @base.null()
      } else {
        today.add_days(5)
      }
      let spot_settlement = if reset_domestic {
        today.add_days(2)
      } else {
        explicit_spot_settlement
      }
      let swap = @fx.MtMCrossCurrencyBasisSwap::new(
        @fx.PayFxBaseCurrency,
        100.0,
        domestic,
        schedule,
        index,
        0.02,
        1.0,
        125.0,
        foreign,
        schedule,
        index,
        0.03,
        1.0,
        reset_domestic,
        fx_reset_fixing_days=2,
        fx_reset_fixing_calendar=calendar,
      )
      let engine = @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
        domestic,
        domestic_curve,
        foreign,
        foreign_curve,
        spot_fx,
        include_settlement_date_flows=true,
        settlement_date=start,
        npv_date=valuation_date,
        spot_fx_settle_date=explicit_spot_settlement,
      )
      assert_eq(engine.domestic_currency().code(), "USD")
      assert_eq(engine.foreign_currency().code(), "EUR")
      let domestic_view = engine.domestic_ccy_discount_curve()
      let foreign_view = engine.foreign_ccy_discount_curve()
      let spot_view = engine.spot_fx()
      @fx.set_mtm_cross_currency_basis_swap_pricing_engine(swap, engine)

      // After the initial valuation, change exactly one market input at a time.
      for
        (domestic_value, foreign_value, spot) in [
          (0.05, 0.02, 1.25),
          (0.05, 0.02, 1.5),
          (0.06, 0.02, 1.5),
          (0.06, 0.03, 1.5),
        ] {
        domestic_rate.set_value(domestic_value)
        foreign_rate.set_value(foreign_value)
        quote.set_value(spot)
        let npv = @valuation.Instrument::npv(swap)
        assert_eq(@quotes.Quote::value(spot_view.get()), spot)
        let domestic_df = domestic_view.get()
        let foreign_df = foreign_view.get()
        let domestic_valuation_df = domestic_df.discount(valuation_date)
        let foreign_valuation_df = foreign_df.discount(valuation_date)
        let domestic_end_df = domestic_df.discount(maturity)
        let foreign_end_df = foreign_df.discount(maturity)
        let domestic_start_df = domestic_df.discount(start)
        let foreign_start_df = foreign_df.discount(start)
        let fx_at_reference = spot *
          domestic_df.discount(spot_settlement) /
          foreign_df.discount(spot_settlement)
        let fx_at_valuation = fx_at_reference *
          foreign_valuation_df /
          domestic_valuation_df
        let fx_at_reset = fx_at_reference * foreign_start_df / domestic_start_df
        let (reset_rate, domestic_nominal, foreign_nominal) = if reset_domestic {
          (fx_at_reset, 125.0 * fx_at_reset, 125.0)
        } else {
          (1.0 / fx_at_reset, 100.0, 100.0 / fx_at_reset)
        }
        let domestic_npv = -domestic_nominal *
          (1.02 * domestic_end_df - domestic_start_df) /
          domestic_valuation_df
        let foreign_npv = foreign_nominal *
          (1.03 * foreign_end_df - foreign_start_df) /
          foreign_valuation_df
        let domestic_bps = -0.0001 *
          domestic_nominal *
          domestic_end_df /
          domestic_valuation_df
        let foreign_bps = 0.0001 *
          foreign_nominal *
          foreign_end_df /
          foreign_valuation_df
        @testkit.assert_close_fraction(
          npv,
          domestic_npv + fx_at_valuation * foreign_npv,
          tolerance,
        )
        @testkit.assert_close_fraction(
          swap.in_ccy_leg_npv(0),
          domestic_npv,
          tolerance,
        )
        @testkit.assert_close_fraction(
          swap.in_ccy_leg_npv(1),
          foreign_npv,
          tolerance,
        )
        @testkit.assert_close_fraction(
          swap.in_ccy_leg_bps(0),
          domestic_bps,
          tolerance,
        )
        @testkit.assert_close_fraction(
          swap.in_ccy_leg_bps(1),
          foreign_bps,
          tolerance,
        )
        @testkit.assert_close_fraction(
          @swap.Swap::leg_bps(swap, 1),
          fx_at_valuation * foreign_bps,
          tolerance,
        )
        assert_eq(@valuation.Instrument::valuation_date(swap), valuation_date)
        assert_eq(@swap.Swap::npv_date_discount(swap), domestic_valuation_df)
        assert_eq(swap.npv_date_discounts(1), foreign_valuation_df)
        assert_eq(@swap.Swap::start_discounts(swap, 0), domestic_start_df)
        assert_eq(@swap.Swap::end_discounts(swap, 1), foreign_end_df)

        let rates = swap.fxResetRates()
        let notionals = swap.fxResetNotionals()
        assert_eq(rates.length(), 1)
        assert_eq(notionals.length(), 1)
        @testkit.assert_close_fraction(rates[0], reset_rate, tolerance)
        @testkit.assert_close_fraction(
          notionals[0],
          if reset_domestic {
            domestic_nominal
          } else {
            foreign_nominal
          },
          tolerance,
        )
      }
      for cashflow in swap.resettingLeg() {
        if @fx.as_fx_reset_coupon(cashflow) is Some(coupon) {
          assert_true(@core.CashFlow::as_coupon(cashflow) is Some(_))
          assert_true(coupon.fxResetPricer() is None)
        }
        if @fx.as_fx_reset_notional_exchange(cashflow) is Some(exchange) {
          assert_true(exchange.fxResetPricer() is None)
        }
      }
    }
  }) catch {
    @base.QlError::_ as error => fail(error.message())
    error => raise error
  }
}

///|
test "MtM discounting applies settlement inclusion and reports leg errors" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2026, 1, 5)
    let tomorrow = today.add_days(1)
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    @observe.Settings::set(
      evaluation_date=Some(today),
      include_todays_cash_flows=None,
    )
    let domestic = mtm_discount_handle(today, 0.0, dc)
    let foreign = mtm_discount_handle(today, 0.0, dc)
    let spot = @quotes.make_quote_handle(2.0)
    let usd = @currencies.usd_currency()
    let eur = @currencies.eur_currency()
    let engine = @fx.DiscountingMtMCrossCurrencyBasisSwapEngine::new(
      usd, domestic, eur, foreign, spot,
    )
    let core = @fx.MtMCrossCurrencyBasisSwapEngine::mtm_core(engine)
    let args = core.get_arguments()
    args.swap_arguments.legs = [
      [@core.SimpleCashFlow::new(100.0, today)],
      [@core.SimpleCashFlow::new(30.0, tomorrow)],
    ]
    args.swap_arguments.payer = [-1.0, 1.0]
    args.swap_arguments.currencies = [usd, eur]
    args.resetting_leg_index = 1
    args.constant_leg_index = 0
    args.fx_base_spread = 0.0
    args.fx_quote_spread = 0.0
    let results = @valuation.InstrumentEngineResults::instrument_results(
      core.get_results(),
    )
    @observe.Settings::set(include_reference_date_events=false)
    engine.calculate()
    assert_eq(results.value, Some(60.0))
    @observe.Settings::set(include_reference_date_events=true)
    engine.calculate()
    assert_eq(results.value, Some(-40.0))

    let domestic_view = engine.domestic_ccy_discount_curve()
    let foreign_view = engine.foreign_ccy_discount_curve()
    let spot_view = engine.spot_fx()
    args.swap_arguments.legs[0] = [@core.SimpleCashFlow::new(100.0, tomorrow)]
    let new_domestic : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.10, dc,
    )
    let new_foreign : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
      today, 0.20, dc,
    )
    let domestic_discount = new_domestic.discount(tomorrow)
    let foreign_discount = new_foreign.discount(tomorrow)

    domestic.reset()
    assert_true(domestic_view.empty())
    assert_true(!foreign_view.empty())
    let empty_domestic = Ok(engine.calculate()) catch { error => Err(error) }
    assert_true(
      empty_domestic
      is Err(
        @base.QlError::Requirement(
          "Discounting term structure handle is empty.",
        ),
      ),
    )
    domestic.link_to(Some(new_domestic))
    assert_true(!domestic_view.empty())
    assert_eq(domestic_view.get().discount(tomorrow), domestic_discount)
    engine.calculate()
    assert_eq(results.value, Some(-100.0 * domestic_discount + 60.0))

    foreign.reset()
    assert_true(foreign_view.empty())
    assert_true(!domestic_view.empty())
    let empty_foreign = Ok(engine.calculate()) catch { error => Err(error) }
    assert_true(
      empty_foreign
      is Err(
        @base.QlError::Requirement(
          "Discounting term structure handle is empty.",
        ),
      ),
    )
    foreign.link_to(Some(new_foreign))
    assert_true(!foreign_view.empty())
    assert_eq(foreign_view.get().discount(tomorrow), foreign_discount)
    engine.calculate()
    assert_eq(
      results.value,
      Some(-100.0 * domestic_discount + 60.0 * foreign_discount),
    )

    spot.reset()
    assert_true(spot_view.empty())
    let empty_spot = Ok(engine.calculate()) catch { error => Err(error) }
    assert_true(
      empty_spot
      is Err(@base.QlError::Requirement("FX spot quote handle is empty.")),
    )
    spot.link_to(Some(@quotes.SimpleQuote::new(Some(3.0))))
    assert_true(!spot_view.empty())
    assert_eq(@quotes.Quote::value(spot_view.get()), 3.0)
    engine.calculate()
    @testkit.assert_close_fraction(
      results.value.unwrap(),
      -100.0 * domestic_discount + 90.0 * foreign_discount,
      1.0e-12,
    )

    args.swap_arguments.currencies[1] = @currencies.gbp_currency()
    let result = Ok(engine.calculate()) catch { error => Err(error) }
    assert_true(
      result
      is Err(
        @base.QlError::Failure(
          "2nd leg: leg ccy (GBP) must be domesticCcy (USD) or foreignCcy (EUR)",
        ),
      ),
    )
  })
}
