// Ported from QuantLib v1.44 ql/pricingengines/forward/replicatingvarianceswapengine.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Warren Chou
// Copyright (C) 2007, 2008 StatPro Italia srl

///|
/// Variance swap engine replicating log payoff with vanilla options.
pub struct ReplicatingVarianceSwapEngine {
  core : @valuation.GenericEngine[
    @options.VarianceSwapArguments,
    @options.VarianceSwapResults,
  ]
  process : @equity.GeneralizedBlackScholesProcess
  dk : Double
  call_strikes : Array[Double]
  put_strikes : Array[Double]
}

///|
pub fn ReplicatingVarianceSwapEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  dk~ : Double = 5.0,
  call_strikes~ : Array[Double] = [],
  put_strikes~ : Array[Double] = [],
) -> Self raise @base.QlError {
  @base.ql_require(
    !call_strikes.is_empty() && !put_strikes.is_empty(),
    "no strike(s) given",
  )
  let mut min_put = put_strikes[0]
  let mut max_put = put_strikes[0]
  for strike in put_strikes {
    min_put = @cmp.minimum(min_put, strike)
    max_put = @cmp.maximum(max_put, strike)
  }
  let mut min_call = call_strikes[0]
  for strike in call_strikes {
    min_call = @cmp.minimum(min_call, strike)
  }
  @base.ql_require(min_put > 0.0, "min put strike must be positive")
  @base.ql_require(min_call == max_put, "min call and max put strikes differ")
  let core = @valuation.GenericEngine::new(
    @options.VarianceSwapArguments::new(),
    @options.VarianceSwapResults::new(),
  )
  @observe.Node::register_with(
    @observe.Observable::node(core),
    @observe.Observable::node(process),
  )
  { core, process, dk, call_strikes, put_strikes, }
}

///|
pub fn ReplicatingVarianceSwapEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.core.get_arguments()
  let results = self.core.get_results()
  @valuation.PricingEngineResults::reset(results)
  @valuation.PricingEngineArguments::validate(arguments)
  let weights = self.compute_option_weights()
  let variance = self.compute_replicating_portfolio(
    weights,
    arguments.maturity_date.unwrap(),
  )
  results.set_variance(variance)
  let risk_free = self.process.risk_free_rate().get()
  let maturity = arguments.maturity_date.unwrap()
  let discount = risk_free.discount(maturity)
  let sign = match arguments.position.unwrap() {
    @valuation.Position::Long => 1.0
    @valuation.Position::Short => -1.0
  }
  let value = sign *
    discount *
    arguments.notional.unwrap() *
    (variance - arguments.strike.unwrap())
  results.base_results.set_values(value~)
  let flattened_weights = Array::make(weights.length() * 2, 0.0)
  for i in 0..<weights.length() {
    flattened_weights[2 * i] = @instruments.StrikedTypePayoff::strike(
      weights[i].0,
    )
    flattened_weights[2 * i + 1] = weights[i].1
  }
  results.base_results.additional_results.set(
    "optionWeights",
    @valuation.AdditionalResult::Vector(flattened_weights),
  )
}

///|
pub fn ReplicatingVarianceSwapEngine::compute_option_weights(
  self : Self,
) -> Array[(&@instruments.StrikedTypePayoff, Double)] raise @base.QlError {
  let weights = Array::new()
  self.compute_side_weights(
    self.call_strikes,
    @valuation.OptionType::Call,
    weights,
  )
  self.compute_side_weights(
    self.put_strikes,
    @valuation.OptionType::Put,
    weights,
  )
  weights
}

///|
fn ReplicatingVarianceSwapEngine::compute_side_weights(
  self : Self,
  available_strikes : Array[Double],
  option_type : @valuation.OptionType,
  weights : Array[(&@instruments.StrikedTypePayoff, Double)],
) -> Unit raise @base.QlError {
  if available_strikes.is_empty() {
    return
  }
  let strikes = available_strikes.copy()
  strikes.sort()
  if option_type == @valuation.OptionType::Put {
    let ascending = strikes.copy()
    for i in 0..<strikes.length() {
      strikes[i] = ascending[ascending.length() - 1 - i]
    }
  }
  let last = strikes[strikes.length() - 1]
  let end_strike = match option_type {
    @valuation.OptionType::Call => last + self.dk
    @valuation.OptionType::Put => @cmp.maximum(last - self.dk, 0.0)
  }
  strikes.push(end_strike)
  let unique_strikes = Array::new()
  for strike in strikes {
    if unique_strikes.is_empty() ||
      unique_strikes[unique_strikes.length() - 1] != strike {
      unique_strikes.push(strike)
    }
  }
  let boundary = unique_strikes[0]
  let mut previous_slope = 0.0
  for i in 0..<(unique_strikes.length() - 1) {
    let low = unique_strikes[i]
    let high = unique_strikes[i + 1]
    let slope_difference = self.compute_log_payoff(high, boundary) -
      self.compute_log_payoff(low, boundary)
    let absolute_difference = if slope_difference < 0.0 {
      -slope_difference
    } else {
      slope_difference
    }
    let strike_interval = if high < low { low - high } else { high - low }
    let slope = absolute_difference / strike_interval
    let weight = if i == 0 { slope } else { slope - previous_slope }
    let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
      option_type, low,
    )
    weights.push((payoff, weight))
    previous_slope = slope
  }
}

///|
pub fn ReplicatingVarianceSwapEngine::compute_log_payoff(
  self : Self,
  strike : Double,
  boundary : Double,
) -> Double raise @base.QlError {
  let time = self.residual_time()
  @base.ql_require(time > 0.0, "non-positive residual time")
  2.0 / time * ((strike - boundary) / boundary - @math.ln(strike / boundary))
}

///|
pub fn ReplicatingVarianceSwapEngine::compute_replicating_portfolio(
  self : Self,
  weights : Array[(&@instruments.StrikedTypePayoff, Double)],
  maturity : @time.Date,
) -> Double raise {
  @base.ql_require(!weights.is_empty(), "no option weights given")
  let exercise = @valuation.EuropeanExercise::new(maturity)
  let engine = @analytic.AnalyticEuropeanEngine::new(self.process)
  let core = @instruments.OneAssetOptionEngine::core(engine)
  let arguments = core.get_arguments()
  let results = core.get_results()
  let mut options_value = 0.0
  for (payoff, weight) in weights {
    @valuation.PricingEngineResults::reset(results)
    arguments.set_payoff(Some(payoff))
    arguments.set_exercise(Some(exercise))
    @valuation.PricingEngineArguments::validate(arguments)
    engine.calculate()
    options_value += results.instrument_results.value.unwrap_or(@base.null()) *
      weight
  }
  let boundary = @instruments.StrikedTypePayoff::strike(weights[0].0)
  let spot = @processes.StochasticProcess1D::x0(self.process)
  let discount = self.risk_free_discount()
  let rate = self.risk_free_rate()
  2.0 * rate -
  2.0 /
  self.residual_time() *
  ((spot / discount - boundary) / boundary + @math.ln(boundary / spot)) +
  options_value / discount
}

///|
pub fn ReplicatingVarianceSwapEngine::risk_free_rate(
  self : Self,
) -> Double raise {
  let curve = self.process.risk_free_rate().get()
  @yield.YieldTermStructure::zero_rate(
    curve,
    self.residual_time(),
    @curvebase.Continuous,
    frequency=@time.NoFrequency,
    extrapolate=true,
  ).rate()
}

///|
pub fn ReplicatingVarianceSwapEngine::risk_free_discount(
  self : Self,
) -> Double raise {
  @yield.YieldTermStructure::discount_time(
    self.process.risk_free_rate().get(),
    self.residual_time(),
  )
}

///|
pub fn ReplicatingVarianceSwapEngine::underlying(
  self : Self,
) -> Double raise @base.QlError {
  @processes.StochasticProcess1D::x0(self.process)
}

///|
pub fn ReplicatingVarianceSwapEngine::residual_time(
  self : Self,
) -> Double raise @base.QlError {
  let maturity = self.core.get_arguments().maturity_date.unwrap()
  @processes.StochasticProcess1D::time(self.process, maturity)
}

///|
pub impl @observe.Observable for ReplicatingVarianceSwapEngine with fn node(
  self,
) {
  @observe.Observable::node(self.core)
}

///|
pub impl @valuation.AbstractPricingEngine for ReplicatingVarianceSwapEngine with fn reset(
  self,
) {
  self.core.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for ReplicatingVarianceSwapEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.VarianceSwapEngine for ReplicatingVarianceSwapEngine with fn core(
  self,
) {
  self.core
}
