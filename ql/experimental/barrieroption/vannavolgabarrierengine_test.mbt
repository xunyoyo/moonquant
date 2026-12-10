// Ported from QuantLib v1.44 ql/experimental/barrieroption/vannavolgabarrierengine.cpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/vannavolgadoublebarrierengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Yue Tian

///|
fn barrier_real_result(
  option : &@valuation.Instrument,
  name : String,
) -> Double raise {
  guard option.result(name) is @valuation.Real(value) else {
    fail("expected a real result for " + name)
  }
  value
}

///|
test "Vanna–Volga barrier results across spot changes" {
  @observe.with_saved_settings(() => {
    let today = @time.Date::new(2013, 3, 5)
    @observe.Settings::set(evaluation_date=Some(today))
    let dc = @daycounters.Actual365Fixed::new().to_day_counter()
    let domestic = double_barrier_flat_yield(today, 0.03, dc)
    let foreign = double_barrier_flat_yield(today, 0.01, dc)
    let spot_quote = @quotes.SimpleQuote::new(Some(100.0))
    let spot = @quotes.quote_handle(spot_quote)
    let atm_quote = @quotes.SimpleQuote::new(Some(0.20))
    let atm = double_barrier_delta_vol_handle(
      @quotes.DeltaVolQuote::with_atm(
        @quotes.quote_handle(atm_quote),
        @quotes.Fwd,
        1.0,
        @quotes.AtmDeltaNeutral,
      ),
    )
    let put = double_barrier_delta_vol_handle(
      @quotes.DeltaVolQuote::new(
        -0.25,
        @quotes.make_quote_handle(0.22),
        1.0,
        @quotes.Fwd,
      ),
    )
    let call = double_barrier_delta_vol_handle(
      @quotes.DeltaVolQuote::new(
        0.25,
        @quotes.make_quote_handle(0.18),
        1.0,
        @quotes.Fwd,
      ),
    )
    let payoff = @instruments.PlainVanillaPayoff::new(@valuation.Call, 100.0)
    let exercise = @valuation.EuropeanExercise::new(today.add_days(365))
    for
      (in_type, out_type, barrier, touched_spot) in [
        (@instruments.UpIn, @instruments.UpOut, 125.0, 125.0),
        (@instruments.DownIn, @instruments.DownOut, 80.0, 80.0),
      ] {
      spot_quote.set_value(100.0)
      let engine = @barrieroption.VannaVolgaBarrierEngine::new(
        atm, put, call, spot, domestic, foreign,
      )
      let knock_in = @options.BarrierOption::new(
        in_type, barrier, 0.0, payoff, exercise,
      )
      let knock_out = @options.BarrierOption::new(
        out_type, barrier, 0.0, payoff, exercise,
      )
      knock_in.set_pricing_engine(engine)
      knock_out.set_pricing_engine(engine)
      let in_price = @valuation.Instrument::npv(knock_in)
      let out_price = @valuation.Instrument::npv(knock_out)
      let vanilla = barrier_real_result(knock_out, "VanillaPrice")
      let lambda = barrier_real_result(knock_out, "lambda")
      assert_true(lambda > 0.0 && lambda < 1.0)
      assert_true(out_price > 0.0)
      @testkit.assert_golden(
        in_price + out_price,
        vanilla,
        atol=1.0e-12,
        rtol=0.0,
      )
      assert_eq(barrier_real_result(knock_out, "BarrierOutPrice"), out_price)
      assert_eq(barrier_real_result(knock_in, "BarrierInPrice"), in_price)
      assert_true(barrier_real_result(knock_out, "StrikeVol") > 0.0)
      atm_quote.set_value(0.21)
      assert_true(@valuation.Instrument::npv(knock_out) != out_price)
      atm_quote.set_value(0.20)
      spot_quote.set_value(touched_spot)
      assert_eq(@valuation.Instrument::npv(knock_out), 0.0)
      assert_eq(
        @valuation.Instrument::npv(knock_in),
        barrier_real_result(knock_in, "VanillaPrice"),
      )
      assert_eq(barrier_real_result(knock_out, "BarrierOutPrice"), 0.0)
      @testkit.assert_golden(
        barrier_real_result(knock_out, "Forward"),
        touched_spot * @math.exp(0.02),
        atol=1.0e-12,
        rtol=0.0,
      )
      assert_true(
        @valuation.Instrument::additional_results(knock_out).get("lambda")
        is None,
      )
    }
    spot_quote.set_value(100.0)
    let engine = @barrieroption.VannaVolgaDoubleBarrierEngine::new(
      atm,
      put,
      call,
      spot,
      domestic,
      foreign,
      (process, series) => {
        @barrier.AnalyticDoubleBarrierEngine::new(process, series~)
      },
      adapt_van_delta=true,
      bs_price_with_smile=10.0,
    )
    let knock_in = @options.DoubleBarrierOption::new(
      @instruments.KnockIn,
      80.0,
      125.0,
      0.0,
      payoff,
      exercise,
    )
    let knock_out = @options.DoubleBarrierOption::new(
      @instruments.KnockOut,
      80.0,
      125.0,
      0.0,
      payoff,
      exercise,
    )
    knock_in.set_pricing_engine(engine)
    knock_out.set_pricing_engine(engine)
    let in_price = @valuation.Instrument::npv(knock_in)
    let out_price = @valuation.Instrument::npv(knock_out)
    let lambda = barrier_real_result(knock_out, "lambda")
    assert_true(lambda > 0.0 && lambda < 1.0)
    assert_true(out_price > 0.0)
    @testkit.assert_golden(in_price + out_price, 10.0, atol=1.0e-12, rtol=0.0)
    assert_eq(barrier_real_result(knock_out, "BarrierOutPrice"), out_price)
    assert_eq(barrier_real_result(knock_in, "BarrierInPrice"), in_price)
    for spot in [79.0, 126.0] {
      spot_quote.set_value(spot)
      assert_eq(@valuation.Instrument::npv(knock_out), 0.0)
      assert_eq(@valuation.Instrument::npv(knock_in), 10.0)
      assert_eq(barrier_real_result(knock_out, "VanillaPrice"), 10.0)
      assert_eq(barrier_real_result(knock_out, "BarrierInPrice"), 10.0)
      assert_eq(barrier_real_result(knock_in, "BarrierOutPrice"), 0.0)
      assert_true(
        @valuation.Instrument::additional_results(knock_out).get("lambda")
        is None,
      )
    }
  })
}
