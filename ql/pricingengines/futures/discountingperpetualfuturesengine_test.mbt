// Ported from QuantLib v1.44 test-suite/perpetualfutures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Hiroto Ogawa

///|
test "perpetualfutures.cpp::testPerpetualFuturesValues" {
  @observe.with_saved_settings(fn() raise {
    let data = [
      (
        @options.Linear,
        @options.FundingWithPreviousSpot,
        3,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.01,
        0.005,
      ),
      (
        @options.Linear,
        @options.FundingWithCurrentSpot,
        3,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.01,
        0.005,
      ),
      (
        @options.Inverse,
        @options.FundingWithPreviousSpot,
        3,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.01,
        0.005,
      ),
      (
        @options.Inverse,
        @options.FundingWithCurrentSpot,
        3,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.01,
        0.005,
      ),
      (
        @options.Linear,
        @options.FundingWithPreviousSpot,
        3,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.01,
        0.005,
      ),
      (
        @options.Linear,
        @options.FundingWithPreviousSpot,
        0,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.2,
        0.005,
      ),
      (
        @options.Inverse,
        @options.FundingWithPreviousSpot,
        0,
        @time.Months,
        10000.0,
        0.04,
        0.02,
        0.2,
        0.005,
      ),
    ]
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@time.NullCalendar::new()),
    )
    let today = @time.Date::new(2024, 1, 1)
    @observe.Settings::set(evaluation_date=Some(today))
    for
      (
        payoff_type,
        funding_type,
        frequency_length,
        frequency_unit,
        spot_value,
        risk_free_rate,
        asset_yield,
        funding_rate,
        interest_diff,
      ) in data {
      let funding_frequency = @time.Period::new(
        frequency_length, frequency_unit,
      )
      let trade = @options.PerpetualFutures::new(
        payoff_type,
        funding_type~,
        funding_frequency~,
        calendar~,
        day_counter~,
      )
      let domestic_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
        today, risk_free_rate, day_counter,
      )
      let foreign_curve : &@yield.YieldTermStructure = @yield.FlatForward::with_rate(
        today, asset_yield, day_counter,
      )
      let domestic_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      let foreign_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(curve => {
          @observe.Observable::node(curve)
        },
      )
      domestic_handle.link_to(Some(domestic_curve))
      foreign_handle.link_to(Some(foreign_curve))
      let spot_quote : &@quotes.Quote = @quotes.SimpleQuote::new(
        Some(spot_value),
      )
      let spot_handle = @quotes.quote_handle(spot_quote)
      let engine = @futures.DiscountingPerpetualFuturesEngine::new(
        domestic_handle,
        foreign_handle,
        spot_handle,
        [0.0],
        [funding_rate],
        [interest_diff],
      )
      trade.set_pricing_engine(engine)
      let calculated = @valuation.Instrument::npv(trade)
      let dt = if frequency_length == 0 {
        0.0
      } else if frequency_unit == @time.Years {
        frequency_length.to_double()
      } else {
        frequency_length.to_double() / 12.0
      }
      let expected = if frequency_length > 0 {
        let exp_q = @math.exp(asset_yield * dt)
        let exp_r = @math.exp(risk_free_rate * dt)
        match (payoff_type, funding_type) {
          (@options.Linear, @options.FundingWithPreviousSpot) =>
            spot_value *
            (funding_rate - interest_diff) *
            exp_q /
            (exp_q - exp_r + funding_rate * exp_q)
          (@options.Linear, @options.FundingWithCurrentSpot) =>
            spot_value *
            (funding_rate - interest_diff) *
            exp_r /
            (exp_q - exp_r + funding_rate * exp_r)
          (@options.Inverse, @options.FundingWithPreviousSpot) =>
            spot_value *
            (exp_r - exp_q + funding_rate * exp_r) /
            (funding_rate - interest_diff) /
            exp_r
          (@options.Inverse, @options.FundingWithCurrentSpot) =>
            spot_value *
            (exp_r - exp_q + funding_rate * exp_q) /
            (funding_rate - interest_diff) /
            exp_q
          _ => @base.ql_fail("unexpected payoff or funding type")
        }
      } else {
        match payoff_type {
          @options.Linear =>
            spot_value *
            (funding_rate - interest_diff) /
            (asset_yield - risk_free_rate + funding_rate)
          @options.Inverse =>
            spot_value *
            (risk_free_rate - asset_yield + funding_rate) /
            (funding_rate - interest_diff)
          _ => @base.ql_fail("unexpected payoff type")
        }
      }
      @testkit.assert_close_fraction(calculated, expected, 1.0e-6)
    }
  })
}
