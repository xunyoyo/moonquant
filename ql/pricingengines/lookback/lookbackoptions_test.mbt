// Ported from QuantLib v1.44 test-suite/lookbackoptions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003, 2004 Ferdinando Ametrano
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2006 Warren Chou

///|
priv struct LookbackTestMarket {
  spot : @quotes.SimpleQuote
  dividend : @quotes.SimpleQuote
  rate : @quotes.SimpleQuote
  volatility : @quotes.SimpleQuote
  dividend_curve : @observe.Handle[&@yield.YieldTermStructure]
  rate_curve : @observe.Handle[&@yield.YieldTermStructure]
  volatility_curve : @observe.Handle[&@equityfx.BlackVolTermStructure]
}

///|
fn LookbackTestMarket::new(today : @time.Date) -> Self raise {
  let dc = @daycounters.Actual360::new().to_day_counter()
  let spot = @quotes.SimpleQuote::new(Some(0.0))
  let dividend = @quotes.SimpleQuote::new(Some(0.0))
  let rate = @quotes.SimpleQuote::new(Some(0.0))
  let volatility = @quotes.SimpleQuote::new(Some(0.0))
  let dividend_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  dividend_curve.link_to(
    Some(
      @yield.FlatForward::new(
        today,
        @quotes.quote_handle(dividend),
        day_counter=dc,
      ),
    ),
  )
  let rate_curve : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  rate_curve.link_to(
    Some(
      @yield.FlatForward::new(today, @quotes.quote_handle(rate), day_counter=dc),
    ),
  )
  let volatility_curve : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(curve => {
      @observe.Observable::node(curve)
    },
  )
  volatility_curve.link_to(
    Some(
      @equityfx.BlackConstantVol::with_reference_date_quote(
        today,
        @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
        @quotes.quote_handle(volatility),
        dc,
      ),
    ),
  )
  {
    spot,
    dividend,
    rate,
    volatility,
    dividend_curve,
    rate_curve,
    volatility_curve,
  }
}

///|
fn LookbackTestMarket::process(
  self : Self,
  spot : Double,
  dividend : Double,
  rate : Double,
  volatility : Double,
) -> @equity.GeneralizedBlackScholesProcess raise {
  self.spot.set_value(spot)
  self.dividend.set_value(dividend)
  self.rate.set_value(rate)
  self.volatility.set_value(volatility)
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(self.spot),
    self.dividend_curve,
    self.rate_curve,
    self.volatility_curve,
  )
}

///|
fn lookback_test_date(today : @time.Date, years : Double) -> @time.Date raise {
  today.add_days((years * 360.0).round().to_int())
}

///|
test "lookbackoptions.cpp::testAnalyticContinuousFloatingLookback" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = LookbackTestMarket::new(today)
    // Haug (1998), pp. 61–62, then Broadie, Glasserman & Kou (1999), pp. 70–74.
    let cases : Array[
      (
        @valuation.OptionType,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
        Double,
      ),
    ] = [
      (Call, 100.0, 120.0, 0.06, 0.10, 0.50, 0.30, 25.3533),
      (Call, 100.0, 100.0, 0.00, 0.05, 1.00, 0.30, 23.7884),
      (Call, 100.0, 100.0, 0.00, 0.05, 0.20, 0.30, 10.7190),
      (Call, 100.0, 110.0, 0.00, 0.05, 0.20, 0.30, 14.4597),
      (Put, 100.0, 100.0, 0.00, 0.10, 0.50, 0.30, 15.3526),
      (Put, 110.0, 100.0, 0.00, 0.10, 0.50, 0.30, 16.8468),
      (Put, 120.0, 100.0, 0.00, 0.10, 0.50, 0.30, 21.0645),
    ]
    for (kind, minmax, spot, dividend, rate, years, vol, expected) in cases {
      let process = market.process(spot, dividend, rate, vol)
      let payoff = @instruments.FloatingTypePayoff::new(kind)
      let exercise = @valuation.EuropeanExercise::new(
        lookback_test_date(today, years),
      )
      let option = @options.ContinuousFloatingLookbackOption::new(
        minmax, payoff, exercise,
      )
      option.set_pricing_engine(
        @lookback.AnalyticContinuousFloatingLookbackEngine::new(process),
      )
      @testkit.assert_golden(
        @valuation.Instrument::npv(option),
        expected,
        atol=1.0e-4,
        rtol=0.0,
      )
    }
  })
}

///|
test "lookbackoptions.cpp::testAnalyticContinuousFixedLookback" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = LookbackTestMarket::new(today)
    // Haug (1998), pp. 63–64. Results for volatilities 0.10, 0.20, 0.30.
    let cases : Array[
      (@valuation.OptionType, Double, Double, (Double, Double, Double)),
    ] = [
      (Call, 0.50, 95.0, (13.2687, 18.9263, 24.9857)),
      (Call, 0.50, 100.0, (8.5126, 14.1702, 20.2296)),
      (Call, 0.50, 105.0, (4.3908, 9.8905, 15.8512)),
      (Call, 1.00, 95.0, (18.3241, 26.0731, 34.7116)),
      (Call, 1.00, 100.0, (13.8000, 21.5489, 30.1874)),
      (Call, 1.00, 105.0, (9.5445, 17.2965, 25.9002)),
      (Put, 0.50, 95.0, (0.6899, 4.4448, 8.9213)),
      (Put, 0.50, 100.0, (3.3917, 8.3177, 13.1579)),
      (Put, 0.50, 105.0, (8.1478, 13.0739, 17.9140)),
      (Put, 1.00, 95.0, (1.0534, 6.2813, 12.2376)),
      (Put, 1.00, 100.0, (3.8079, 10.1294, 16.3889)),
      (Put, 1.00, 105.0, (8.3321, 14.6536, 20.9130)),
    ]
    for (kind, years, strike, (low, middle, high)) in cases {
      for (vol, expected) in [(0.10, low), (0.20, middle), (0.30, high)] {
        let process = market.process(100.0, 0.00, 0.10, vol)
        let payoff = @instruments.PlainVanillaPayoff::new(kind, strike)
        let exercise = @valuation.EuropeanExercise::new(
          lookback_test_date(today, years),
        )
        let option = @options.ContinuousFixedLookbackOption::new(
          100.0, payoff, exercise,
        )
        option.set_pricing_engine(
          @lookback.AnalyticContinuousFixedLookbackEngine::new(process),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=1.0e-4,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "lookbackoptions.cpp::testAnalyticContinuousPartialFloatingLookback" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = LookbackTestMarket::new(today)
    let exercise = @valuation.EuropeanExercise::new(
      lookback_test_date(today, 1.0),
    )
    // Haug (2006), p. 146. Results for partial-period ends 0.25, 0.50, 0.75.
    let cases : Array[
      (@valuation.OptionType, Double, Double, (Double, Double, Double)),
    ] = [
      (Call, 0.10, 90.0, (8.6524, 9.2128, 9.5567)),
      (Call, 0.10, 110.0, (10.5751, 11.2601, 11.6804)),
      (Call, 0.20, 90.0, (13.3402, 14.5121, 15.314)),
      (Call, 0.20, 110.0, (16.3047, 17.737, 18.7171)),
      (Call, 0.30, 90.0, (17.9831, 19.6618, 20.8493)),
      (Call, 0.30, 110.0, (21.9793, 24.0311, 25.4825)),
      (Put, 0.10, 90.0, (2.7189, 3.4639, 4.1912)),
      (Put, 0.10, 110.0, (3.3231, 4.2336, 5.1226)),
      (Put, 0.20, 90.0, (7.9153, 9.5825, 11.0362)),
      (Put, 0.20, 110.0, (9.6743, 11.7119, 13.4887)),
      (Put, 0.30, 90.0, (13.4719, 16.1495, 18.4071)),
      (Put, 0.30, 110.0, (16.4657, 19.7383, 22.4976)),
    ]
    for (kind, vol, spot, (first, middle, last)) in cases {
      for (end, expected) in [(0.25, first), (0.50, middle), (0.75, last)] {
        let process = market.process(spot, 0.0, 0.06, vol)
        let payoff = @instruments.FloatingTypePayoff::new(kind)
        let option = @options.ContinuousPartialFloatingLookbackOption::new(
          spot,
          1.0,
          lookback_test_date(today, end),
          payoff,
          exercise,
        )
        option.set_pricing_engine(
          @lookback.AnalyticContinuousPartialFloatingLookbackEngine::new(
            process,
          ),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=1.0e-4,
          rtol=0.0,
        )
      }
    }
  })
}

///|
test "lookbackoptions.cpp::testAnalyticContinuousPartialFixedLookback" {
  @observe.with_saved_settings(fn() raise {
    let today = @time.Date::new(2026, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    let market = LookbackTestMarket::new(today)
    let exercise = @valuation.EuropeanExercise::new(
      lookback_test_date(today, 1.0),
    )
    // Haug (2006), p. 148. Results for partial-period starts 0.25, 0.50, 0.75.
    let cases : Array[
      (@valuation.OptionType, Double, Double, (Double, Double, Double)),
    ] = [
      (Call, 0.10, 90.0, (20.2845, 19.6239, 18.6244)),
      (Call, 0.10, 110.0, (4.0432, 3.958, 3.7015)),
      (Call, 0.20, 90.0, (27.5385, 25.8126, 23.4957)),
      (Call, 0.20, 110.0, (11.4895, 10.8995, 9.8244)),
      (Call, 0.30, 90.0, (35.4578, 32.7172, 29.1473)),
      (Call, 0.30, 110.0, (19.725, 18.4025, 16.2976)),
      (Put, 0.10, 90.0, (0.4973, 0.4632, 0.3863)),
      (Put, 0.10, 110.0, (12.6978, 10.9492, 9.1555)),
      (Put, 0.20, 90.0, (4.5863, 4.1925, 3.5831)),
      (Put, 0.20, 110.0, (19.0255, 16.9433, 14.6505)),
      (Put, 0.30, 90.0, (9.9348, 9.1111, 7.9267)),
      (Put, 0.30, 110.0, (25.2112, 22.8217, 20.0566)),
    ]
    for (kind, vol, strike, (first, middle, last)) in cases {
      for (start, expected) in [(0.25, first), (0.50, middle), (0.75, last)] {
        let process = market.process(100.0, 0.0, 0.06, vol)
        let payoff = @instruments.PlainVanillaPayoff::new(kind, strike)
        let option = @options.ContinuousPartialFixedLookbackOption::new(
          lookback_test_date(today, start),
          payoff,
          exercise,
        )
        option.set_pricing_engine(
          @lookback.AnalyticContinuousPartialFixedLookbackEngine::new(process),
        )
        @testkit.assert_golden(
          @valuation.Instrument::npv(option),
          expected,
          atol=1.0e-4,
          rtol=0.0,
        )
      }
    }
  })
}
