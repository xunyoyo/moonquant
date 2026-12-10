// Ported from QuantLib v1.44 ql/experimental/barrieroption/vannavolgadoublebarrierengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Yue Tian

///|
/// Vanna–Volga engine for double-barrier options.
/// The C++ template engine type is represented by a factory callback.
pub struct VannaVolgaDoubleBarrierEngine {
  priv market : VannaVolgaMarket
  priv adapted_vanilla : Double?
  priv series : Int32
  priv engine_factory : (@equity.GeneralizedBlackScholesProcess, Int32) -> &@options.DoubleBarrierOptionEngine raise
  priv engine : @valuation.GenericEngine[
    @options.DoubleBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn VannaVolgaDoubleBarrierEngine::new(
  atm_vol : @observe.Handle[@quotes.DeltaVolQuote],
  vol_25_put : @observe.Handle[@quotes.DeltaVolQuote],
  vol_25_call : @observe.Handle[@quotes.DeltaVolQuote],
  spot : @observe.Handle[&@quotes.Quote],
  domestic : @observe.Handle[&@yield.YieldTermStructure],
  foreign : @observe.Handle[&@yield.YieldTermStructure],
  engine_factory : (@equity.GeneralizedBlackScholesProcess, Int32) -> &@options.DoubleBarrierOptionEngine raise,
  adapt_van_delta~ : Bool = false,
  bs_price_with_smile~ : Double = 0.0,
  series~ : Int32 = 5,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.DoubleBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  let market = VannaVolgaMarket::new(
    atm_vol,
    vol_25_put,
    vol_25_call,
    spot,
    domestic,
    foreign,
    @observe.Observable::node(engine),
  )
  {
    market,
    engine,
    series,
    engine_factory,
    adapted_vanilla: if adapt_van_delta {
      Some(bs_price_with_smile)
    } else {
      None
    },
  }
}

///|
fn VannaVolgaDoubleBarrierEngine::survival_probability(
  self : Self,
  spot : Double,
  sigma : Double,
  barrier_low : Double,
  barrier_high : Double,
) -> Double raise @base.QlError {
  let time = self.market.maturity
  let root_time = time.sqrt()
  let domestic_rate = @yield.YieldTermStructure::zero_rate(
    self.market.domestic.get(),
    time,
    @curvebase.Continuous,
  ).rate()
  let foreign_rate = @yield.YieldTermStructure::zero_rate(
    self.market.foreign.get(),
    time,
    @curvebase.Continuous,
  ).rate()
  let tilt = ((domestic_rate - foreign_rate) / sigma - sigma / 2.0) * root_time
  let h = @math.ln(barrier_high / spot) / (sigma * root_time)
  let l = @math.ln(barrier_low / spot) / (sigma * root_time)
  let normal = @distributions.CumulativeNormalDistribution::new()
  let mut no_touch = 0.0
  for j in -self.series..<self.series {
    let e_minus = 2.0 * j.to_double() * (h - l) - tilt
    let first = @math.exp(-2.0 * j.to_double() * tilt * (h - l)) *
      (normal.evaluate(h + e_minus) - normal.evaluate(l + e_minus))
    let second = @math.exp(
        -2.0 * j.to_double() * tilt * (h - l) + 2.0 * tilt * h,
      ) *
      (normal.evaluate(-h + e_minus) - normal.evaluate(l - 2.0 * h + e_minus))
    no_touch += first - second
  }
  no_touch
}

///|
pub fn VannaVolgaDoubleBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.barrier_type is Some(barrier_type) else {
    return @base.ql_fail("Invalid barrier type")
  }
  @base.ql_require(
    barrier_type == @instruments.KnockIn ||
    barrier_type == @instruments.KnockOut,
    "Only same type barrier supported",
  )
  let spot = @quotes.Quote::value(self.market.spot.get())
  let atm_sigma = self.market.atm_vol.get().value()
  let spot_quote = @quotes.SimpleQuote::new(Some(spot))
  let vol_quote = @quotes.SimpleQuote::new(Some(atm_sigma))
  let process = self.market.flat_process(spot_quote, vol_quote)
  let engine = (self.engine_factory)(process, self.series)
  let smile = self.market.smile(spot, atm_sigma)
  guard arguments.payoff is Some(payoff) else {
    return @base.ql_fail("missing payoff")
  }
  let strike = payoff.strike()
  let strike_vol = smile.strike_vol(strike, smile.foreign_discount)
  let vanilla = smile.black_price(
    @instruments.TypePayoff::option_type(payoff),
    strike,
    strike_vol,
  )
  let results = @valuation.InstrumentEngineResults::instrument_results(
    self.engine.get_results(),
  )
  let low = arguments.barrier_lo.unwrap_or(@base.null())
  let high = arguments.barrier_hi.unwrap_or(@base.null())
  let knock_out = barrier_type == @instruments.KnockOut
  if spot > high || spot < low {
    let effective_vanilla = self.adapted_vanilla.unwrap_or(vanilla)
    vanna_volga_set_results(
      results, knock_out, effective_vanilla, effective_vanilla, 0.0,
    )
    results.additional_results.remove("lambda")
    return
  }
  let (in_price, out_price, survival) = {
    guard arguments.exercise is Some(exercise) else {
      return @base.ql_fail("null exercise given")
    }
    let option = @options.DoubleBarrierOption::new(
      @instruments.KnockOut,
      low,
      high,
      arguments.rebate.unwrap_or(@base.null()),
      payoff,
      exercise,
    )
    option.set_pricing_engine(engine)
    let base_price = @valuation.Instrument::npv(option)
    let call_bs = smile.black_price(Call, smile.call_strike, atm_sigma)
    let put_bs = smile.black_price(Put, smile.put_strike, atm_sigma)
    let call_market = smile.black_price(
      Call,
      smile.call_strike,
      smile.call_sigma,
    )
    let put_market = smile.black_price(Put, smile.put_strike, smile.put_sigma)
    let greeks = vanna_volga_barrier_greeks(
      () => {
        @valuation.Instrument::recalculate(option)
        @valuation.Instrument::npv(option)
      },
      base_price,
      spot_quote,
      vol_quote,
      0.001,
    )
    let hedge = smile.hedge_matrix()
    let weights = @linear_algebra.inverse(hedge).mul_vector(greeks)
    let survival = self.survival_probability(
      @quotes.Quote::value(spot_quote),
      @quotes.Quote::value(vol_quote),
      low,
      high,
    )
    let adjustment = weights[1] * (call_market - call_bs) +
      weights[2] * (put_market - put_bs)
    let (in_price, out_price) = vanna_volga_prices(
      base_price,
      survival,
      adjustment,
      vanilla,
      self.adapted_vanilla,
    )
    (in_price, out_price, survival)
  }
  vanna_volga_set_results(results, knock_out, vanilla, in_price, out_price)
  results.additional_results["lambda"] = @valuation.Real(survival)
}

///|
pub impl @valuation.AbstractPricingEngine for VannaVolgaDoubleBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for VannaVolgaDoubleBarrierEngine with fn calculate(
  self,
) raise {
  VannaVolgaDoubleBarrierEngine::calculate(self)
}

///|
pub impl @observe.Observable for VannaVolgaDoubleBarrierEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @options.DoubleBarrierOptionEngine for VannaVolgaDoubleBarrierEngine with fn core(
  self,
) {
  self.engine
}
