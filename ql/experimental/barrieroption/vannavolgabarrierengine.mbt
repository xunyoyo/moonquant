// Ported from QuantLib v1.44 ql/experimental/barrieroption/vannavolgabarrierengine.hpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/vannavolgabarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013 Yue Tian

///|
priv struct VannaVolgaMarket {
  atm_vol : @observe.Handle[@quotes.DeltaVolQuote]
  put_vol : @observe.Handle[@quotes.DeltaVolQuote]
  call_vol : @observe.Handle[@quotes.DeltaVolQuote]
  spot : @observe.Handle[&@quotes.Quote]
  domestic : @observe.Handle[&@yield.YieldTermStructure]
  foreign : @observe.Handle[&@yield.YieldTermStructure]
  maturity : Double
}

///|
fn VannaVolgaMarket::new(
  atm_vol : @observe.Handle[@quotes.DeltaVolQuote],
  put_vol : @observe.Handle[@quotes.DeltaVolQuote],
  call_vol : @observe.Handle[@quotes.DeltaVolQuote],
  spot : @observe.Handle[&@quotes.Quote],
  domestic : @observe.Handle[&@yield.YieldTermStructure],
  foreign : @observe.Handle[&@yield.YieldTermStructure],
  node : @observe.Node,
) -> Self raise @base.QlError {
  let maturity = atm_vol.get().maturity()
  let put = put_vol.get()
  @base.ql_require(
    put.delta() == -0.25,
    "25 delta put is required by vanna volga method",
  )
  let call = call_vol.get()
  @base.ql_require(
    call.delta() == 0.25,
    "25 delta call is required by vanna volga method",
  )
  @base.ql_require(
    put.maturity() == call.maturity() && put.maturity() == maturity,
    "Maturity of 3 vols are not the same",
  )
  @base.ql_require(!domestic.empty(), "domestic yield curve is not defined")
  @base.ql_require(!foreign.empty(), "foreign yield curve is not defined")
  node.register_with(@observe.Observable::node(atm_vol))
  node.register_with(@observe.Observable::node(put_vol))
  node.register_with(@observe.Observable::node(call_vol))
  node.register_with(@observe.Observable::node(spot))
  node.register_with(@observe.Observable::node(domestic))
  node.register_with(@observe.Observable::node(foreign))
  { atm_vol, put_vol, call_vol, spot, domestic, foreign, maturity, }
}

///|
fn VannaVolgaMarket::flat_process(
  self : Self,
  spot : @quotes.SimpleQuote,
  volatility : @quotes.SimpleQuote,
) -> @equity.GeneralizedBlackScholesProcess raise @base.QlError {
  let evaluation_date = match @observe.Settings::current().evaluation_date() {
    Some(date) => date
    None => @time.Date::todays_date()
  }
  let curve : &@equityfx.BlackVolTermStructure = @equityfx.BlackConstantVol::with_reference_date_quote(
    evaluation_date,
    @time.Calendar::new(implementation=Some(@time.NullCalendar::new())),
    @quotes.quote_handle(volatility),
    @daycounters.Actual365Fixed::new().to_day_counter(),
  )
  let vol_handle = @observe.Handle::new(curve => {
    @observe.Observable::node(curve)
  })
  vol_handle.link_to(Some(curve))
  @equity.GeneralizedBlackScholesProcess::new(
    @quotes.quote_handle(spot),
    self.foreign,
    self.domestic,
    vol_handle,
  )
}

///|
priv struct VannaVolgaSmile {
  spot : Double
  maturity : Double
  domestic_discount : Double
  foreign_discount : Double
  forward : Double
  atm_sigma : Double
  put_sigma : Double
  call_sigma : Double
  atm_strike : Double
  put_strike : Double
  call_strike : Double
}

///|
fn VannaVolgaMarket::smile(
  self : Self,
  spot : Double,
  atm_sigma : Double,
) -> VannaVolgaSmile raise {
  let maturity = self.maturity
  let root_time = maturity.sqrt()
  let domestic_discount = @yield.YieldTermStructure::discount_time(
    self.domestic.get(),
    maturity,
  )
  let foreign_discount = @yield.YieldTermStructure::discount_time(
    self.foreign.get(),
    maturity,
  )
  let atm = self.atm_vol.get()
  let atm_strike = @formulas.BlackDeltaCalculator::new(
    Call,
    atm.delta_type(),
    spot,
    domestic_discount,
    foreign_discount,
    atm_sigma * root_time,
  ).atm_strike(atm.atm_type())
  let call = self.call_vol.get()
  let put = self.put_vol.get()
  let call_sigma = call.value()
  let put_sigma = put.value()
  let put_strike = @formulas.BlackDeltaCalculator::new(
    Put,
    put.delta_type(),
    spot,
    domestic_discount,
    foreign_discount,
    put_sigma * root_time,
  ).strike_from_delta(-0.25)
  let call_strike = @formulas.BlackDeltaCalculator::new(
    Call,
    call.delta_type(),
    spot,
    domestic_discount,
    foreign_discount,
    call_sigma * root_time,
  ).strike_from_delta(0.25)
  {
    spot,
    maturity,
    domestic_discount,
    foreign_discount,
    forward: spot * foreign_discount / domestic_discount,
    atm_sigma,
    put_sigma,
    call_sigma,
    atm_strike,
    put_strike,
    call_strike,
  }
}

///|
fn VannaVolgaSmile::strike_vol(
  self : Self,
  strike : Double,
  interpolation_domestic_discount : Double,
) -> Double raise @base.QlError {
  let interpolation = VannaVolga::new(
    self.spot,
    interpolation_domestic_discount,
    self.foreign_discount,
    self.maturity,
  ).interpolate([self.put_strike, self.atm_strike, self.call_strike], [
    self.put_sigma,
    self.atm_sigma,
    self.call_sigma,
  ])
  interpolation.call(strike, allow_extrapolation=true)
}

///|
fn VannaVolgaSmile::black_price(
  self : Self,
  option_type : @valuation.OptionType,
  strike : Double,
  sigma : Double,
) -> Double raise @base.QlError {
  @formulas.black_formula(
    option_type,
    strike,
    self.forward,
    sigma * self.maturity.sqrt(),
    discount=self.domestic_discount,
  )
}

///|
fn VannaVolgaSmile::greeks(
  self : Self,
  strike : Double,
  normal : @distributions.NormalDistribution,
) -> (Double, Double, Double) {
  let root_time = self.maturity.sqrt()
  let std_dev = self.atm_sigma * root_time
  let d1 = (
      @math.ln(self.forward / strike) +
      0.5 * self.atm_sigma * self.atm_sigma * self.maturity
    ) /
    std_dev
  let vega = self.spot * normal.evaluate(d1) * root_time * self.foreign_discount
  let vanna = vega / self.spot * (1.0 - d1 / std_dev)
  let volga = vega * d1 * (d1 - std_dev) / self.atm_sigma
  (vega, vanna, volga)
}

///|
fn VannaVolgaSmile::hedge_matrix(
  self : Self,
) -> @linear_algebra.Matrix raise @base.QlError {
  let normal = @distributions.NormalDistribution::new()
  let (vega_atm, vanna_atm, volga_atm) = self.greeks(self.atm_strike, normal)
  let (vega_call, vanna_call, volga_call) = self.greeks(
    self.call_strike,
    normal,
  )
  let (vega_put, vanna_put, volga_put) = self.greeks(self.put_strike, normal)
  @linear_algebra.Matrix::from_rows([
    [vega_atm, vega_call, vega_put],
    [vanna_atm, vanna_call, vanna_put],
    [volga_atm, volga_call, volga_put],
  ])
}

///|
fn vanna_volga_barrier_greeks(
  price : () -> Double raise,
  base_price : Double,
  spot_quote : @quotes.SimpleQuote,
  vol_quote : @quotes.SimpleQuote,
  vega_shift : Double,
) -> @linear_algebra.QlArray raise {
  let volga_shift = 0.0001
  let vanna_shift = 0.0001
  let spot_shift = 0.0001 * @quotes.Quote::value(spot_quote)
  let sigma = @quotes.Quote::value(vol_quote)
  vol_quote.set_value(sigma + vega_shift)
  let vega = (price() - base_price) / vega_shift
  let reset_sigma = @quotes.Quote::value(vol_quote) - vega_shift
  vol_quote.set_value(reset_sigma + volga_shift)
  let shifted_base = price()
  vol_quote.set_value(@quotes.Quote::value(vol_quote) + vega_shift)
  let shifted_vega = (price() - shifted_base) / vega_shift
  let volga = (shifted_vega - vega) / volga_shift
  vol_quote.set_value(
    @quotes.Quote::value(vol_quote) - volga_shift - vega_shift,
  )

  let delta = fn() raise {
    spot_quote.set_value(@quotes.Quote::value(spot_quote) + spot_shift)
    let up = price()
    spot_quote.set_value(@quotes.Quote::value(spot_quote) - 2.0 * spot_shift)
    let down = price()
    spot_quote.set_value(@quotes.Quote::value(spot_quote) + spot_shift)
    (up - down) / (2.0 * spot_shift)
  }
  let base_delta = delta()
  vol_quote.set_value(@quotes.Quote::value(vol_quote) + vanna_shift)
  let vanna = (delta() - base_delta) / vanna_shift
  vol_quote.set_value(@quotes.Quote::value(vol_quote) - vanna_shift)
  @linear_algebra.QlArray::from_iter([vega, vanna, volga].iter())
}

///|
fn vanna_volga_prices(
  base_price : Double,
  survival : Double,
  adjustment : Double,
  vanilla : Double,
  adapted_vanilla : Double?,
) -> (Double, Double) {
  let out_price = base_price + survival * adjustment
  let (cap, out_price) = match adapted_vanilla {
    Some(cap) => (cap, out_price + survival * (cap - vanilla))
    None => (vanilla, out_price)
  }
  let out_price = 0.0.max(cap.min(out_price))
  (cap - out_price, out_price)
}

///|
fn vanna_volga_set_results(
  results : @valuation.InstrumentResults,
  knock_out : Bool,
  vanilla : Double,
  in_price : Double,
  out_price : Double,
) -> Unit {
  results.set_values(value=if knock_out { out_price } else { in_price })
  results.additional_results["VanillaPrice"] = @valuation.Real(vanilla)
  results.additional_results["BarrierInPrice"] = @valuation.Real(in_price)
  results.additional_results["BarrierOutPrice"] = @valuation.Real(out_price)
}

///|
/// Vanna–Volga pricing engine for single-barrier options.
pub struct VannaVolgaBarrierEngine {
  priv market : VannaVolgaMarket
  priv adapted_vanilla : Double?
  priv engine : @valuation.GenericEngine[
    @options.BarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
}

///|
pub fn VannaVolgaBarrierEngine::new(
  atm_vol : @observe.Handle[@quotes.DeltaVolQuote],
  vol_25_put : @observe.Handle[@quotes.DeltaVolQuote],
  vol_25_call : @observe.Handle[@quotes.DeltaVolQuote],
  spot : @observe.Handle[&@quotes.Quote],
  domestic : @observe.Handle[&@yield.YieldTermStructure],
  foreign : @observe.Handle[&@yield.YieldTermStructure],
  adapt_van_delta~ : Bool = false,
  bs_price_with_smile~ : Double = 0.0,
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.BarrierOptionArguments::new(),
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
    adapted_vanilla: if adapt_van_delta {
      Some(bs_price_with_smile)
    } else {
      None
    },
  }
}

///|
pub fn VannaVolgaBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.barrier_type is Some(barrier_type) else {
    return @base.ql_require(false, "Invalid barrier type")
  }
  let (up, knock_out) = match barrier_type {
    UpIn => (true, false)
    UpOut => (true, true)
    DownIn => (false, false)
    DownOut => (false, true)
  }
  let spot = @quotes.Quote::value(self.market.spot.get())
  let atm_sigma = self.market.atm_vol.get().value()
  let spot_quote = @quotes.SimpleQuote::new(Some(spot))
  let vol_quote = @quotes.SimpleQuote::new(Some(atm_sigma))
  let process = self.market.flat_process(spot_quote, vol_quote)
  let bs_engine = @barrier.AnalyticBarrierEngine::new(process)
  let smile = self.market.smile(spot, atm_sigma)
  guard arguments.payoff is Some(payoff) else {
    return @base.ql_fail("missing payoff")
  }
  let strike = payoff.strike()
  let strike_vol = smile.strike_vol(strike, smile.domestic_discount)
  let vanilla = smile.black_price(
    @instruments.TypePayoff::option_type(payoff),
    strike,
    strike_vol,
  )
  let results = @valuation.InstrumentEngineResults::instrument_results(
    self.engine.get_results(),
  )
  results.additional_results["Forward"] = @valuation.Real(smile.forward)
  results.additional_results["StrikeVol"] = @valuation.Real(strike_vol)
  let barrier = arguments.barrier.unwrap_or(@base.null())
  if (up && spot >= barrier) || (!up && spot <= barrier) {
    let effective_vanilla = self.adapted_vanilla.unwrap_or(vanilla)
    vanna_volga_set_results(
      results, knock_out, effective_vanilla, effective_vanilla, 0.0,
    )
    results.additional_results.remove("lambda")
    return
  }
  guard arguments.exercise is Some(exercise) else {
    return @base.ql_fail("null exercise given")
  }
  let option = @options.BarrierOption::new(
    if up {
      UpOut
    } else {
      DownOut
    },
    barrier,
    arguments.rebate.unwrap_or(@base.null()),
    payoff,
    exercise,
  )
  option.set_pricing_engine(bs_engine)
  let base_price = @valuation.Instrument::npv(option)
  let call_bs = smile.black_price(Call, smile.call_strike, atm_sigma)
  let put_bs = smile.black_price(Put, smile.put_strike, atm_sigma)
  let call_market = smile.black_price(Call, smile.call_strike, smile.call_sigma)
  let put_market = smile.black_price(Put, smile.put_strike, smile.put_sigma)
  let hedge = smile.hedge_matrix()
  let greeks = vanna_volga_barrier_greeks(
    () => {
      @valuation.Instrument::recalculate(option)
      @valuation.Instrument::npv(option)
    },
    base_price,
    spot_quote,
    vol_quote,
    0.0001,
  )
  let weights = @linear_algebra.inverse(hedge).mul_vector(greeks)
  let time = smile.maturity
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
  let variance_rate = atm_sigma * atm_sigma
  let drift = domestic_rate - foreign_rate - variance_rate / 2.0
  let std_dev = atm_sigma * time.sqrt()
  let bumped_spot = @quotes.Quote::value(spot_quote)
  let h2 = (@math.ln(barrier / bumped_spot) + drift * time) / std_dev
  let h2_prime = (@math.ln(bumped_spot / barrier) + drift * time) / std_dev
  let reflected = @math.pow(barrier / bumped_spot, 2.0 * drift / variance_rate)
  let normal = @distributions.CumulativeNormalDistribution::new()
  let touch = if up {
    normal.evaluate(h2_prime) + reflected * normal.evaluate(-h2)
  } else {
    normal.evaluate(-h2_prime) + reflected * normal.evaluate(h2)
  }
  let survival = 1.0 - touch
  let adjustment = weights[1] * (call_market - call_bs) +
    weights[2] * (put_market - put_bs)
  let (in_price, out_price) = vanna_volga_prices(
    base_price,
    survival,
    adjustment,
    vanilla,
    self.adapted_vanilla,
  )
  vanna_volga_set_results(results, knock_out, vanilla, in_price, out_price)
  results.additional_results["lambda"] = @valuation.Real(survival)
}

///|
pub impl @valuation.AbstractPricingEngine for VannaVolgaBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for VannaVolgaBarrierEngine with fn calculate(
  self,
) raise {
  VannaVolgaBarrierEngine::calculate(self)
}

///|
pub impl @observe.Observable for VannaVolgaBarrierEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @options.BarrierOptionEngine for VannaVolgaBarrierEngine with fn core(
  self,
) {
  self.engine
}
