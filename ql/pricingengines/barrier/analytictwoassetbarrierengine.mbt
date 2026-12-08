// Ported from QuantLib v1.44 ql/pricingengines/barrier/analytictwoassetbarrierengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analytictwoassetbarrierengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2012 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
pub struct AnalyticTwoAssetBarrierEngine {
  priv engine : @valuation.GenericEngine[
    @options.TwoAssetBarrierOptionArguments,
    @valuation.InstrumentResults,
  ]
  priv process1 : @equity.GeneralizedBlackScholesProcess
  priv process2 : @equity.GeneralizedBlackScholesProcess
  priv rho : @observe.Handle[&@quotes.Quote]
}

///|
pub fn AnalyticTwoAssetBarrierEngine::new(
  process1 : @equity.GeneralizedBlackScholesProcess,
  process2 : @equity.GeneralizedBlackScholesProcess,
  rho : @observe.Handle[&@quotes.Quote],
) -> Self raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.TwoAssetBarrierOptionArguments::new(),
    @valuation.InstrumentResults::new(),
  )
  let node = @observe.Observable::node(engine)
  node.register_with(@observe.Observable::node(process1))
  node.register_with(@observe.Observable::node(process2))
  node.register_with(@observe.Observable::node(rho))
  { engine, process1, process2, rho, }
}

///|
pub fn AnalyticTwoAssetBarrierEngine::calculate(self : Self) -> Unit raise {
  let arguments = self.engine.get_arguments()
  guard arguments.payoff is Some(payoff) &&
    @instruments.StrikedTypePayoff::payoff_kind(payoff) ==
    @instruments.PlainVanilla else {
    return @base.ql_require(false, "non-plain payoff given")
  }
  let strike = payoff.strike()
  @base.ql_require(strike > 0.0, "strike must be positive")
  let spot2 = @processes.StochasticProcess1D::x0(self.process2)
  @base.ql_require(spot2 > 0.0, "negative or null underlying given")
  @base.ql_require(
    !@options.TwoAssetBarrierOptionEngine::triggered(self, spot2),
    "barrier touched",
  )
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.DownIn)
  let barrier = arguments.barrier.unwrap_or(@base.null())
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  let is_call = @instruments.TypePayoff::option_type(payoff) == @valuation.Call
  let eta = if is_call { 1.0 } else { -1.0 }
  let (phi, knock_in) = match barrier_type {
    DownOut => (-1.0, false)
    UpOut => (1.0, false)
    DownIn => (-1.0, true)
    UpIn => (1.0, true)
  }
  let spot1 = @processes.StochasticProcess1D::x0(self.process1)
  let t = @processes.StochasticProcess1D::time(
    self.process1,
    @valuation.Exercise::last_date(exercise),
  )
  let zero_rate = fn(curve : &@yield.YieldTermStructure) raise {
    @yield.YieldTermStructure::zero_rate(
      curve,
      t,
      @curvebase.Continuous,
      frequency=@time.NoFrequency,
    ).rate()
  }
  let r = zero_rate(self.process1.risk_free_rate().get())
  let b1 = r - zero_rate(self.process1.dividend_yield().get())
  let b2 = r - zero_rate(self.process2.dividend_yield().get())
  let vol1 = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process1.black_volatility().get(),
    t,
    strike,
  )
  let vol2 = @equityfx.BlackVolTermStructure::black_vol_time(
    self.process2.black_volatility().get(),
    t,
    strike,
  )
  let rho = @quotes.Quote::value(self.rho.get())
  let mu1 = b1 - vol1 * vol1 / 2.0
  let mu2 = b2 - vol2 * vol2 / 2.0
  let std1 = vol1 * t.sqrt()
  let std2 = vol2 * t.sqrt()
  let log_barrier = @math.ln(barrier / spot2)
  let d1 = (@math.ln(spot1 / strike) + (mu1 + vol1 * vol1) * t) / std1
  let d2 = d1 - std1
  let d3 = d1 + 2.0 * rho * log_barrier / std2
  let d4 = d2 + 2.0 * rho * log_barrier / std2
  let e1 = (log_barrier - (mu2 + rho * vol1 * vol2) * t) / std2
  let e2 = e1 + rho * vol1 * t.sqrt()
  let e3 = e1 - 2.0 * log_barrier / std2
  let e4 = e2 - 2.0 * log_barrier / std2
  let discount = @math.exp(-r * t)
  let vanilla = if knock_in {
    let n = @distributions.CumulativeNormalDistribution::new()
    if is_call {
      spot1 * n.evaluate(d1) - strike * discount * n.evaluate(d2)
    } else {
      strike * discount * n.evaluate(-d2) - spot1 * n.evaluate(-d1)
    }
  } else {
    0.0
  }
  let m = @integrals.BivariateCumulativeNormalDistributionDr78::new(
    -eta * phi * rho,
  )
  // QuantLib's B term returns zero for every argument.
  let out = eta *
    spot1 *
    @math.exp((b1 - r) * t) *
    (
      m.call(eta * d1, phi * e1) -
      @math.exp(2.0 * (mu2 + rho * vol1 * vol2) * log_barrier / (vol2 * vol2)) *
      m.call(eta * d3, phi * e3)
    ) -
    eta *
    strike *
    discount *
    (
      m.call(eta * d2, phi * e2) -
      @math.exp(2.0 * mu2 * log_barrier / (vol2 * vol2)) *
      m.call(eta * d4, phi * e4)
    )
  let value = if knock_in { vanilla - (out + 0.0) } else { out + 0.0 }
  self.engine.get_results().set_values(value~)
}

///|
pub impl @observe.Observable for AnalyticTwoAssetBarrierEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticTwoAssetBarrierEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticTwoAssetBarrierEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.TwoAssetBarrierOptionEngine for AnalyticTwoAssetBarrierEngine with fn core(
  self,
) {
  self.engine
}
