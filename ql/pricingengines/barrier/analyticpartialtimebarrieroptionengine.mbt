// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticpartialtimebarrieroptionengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/analyticpartialtimebarrieroptionengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Master IMAFA - Polytech'Nice Sophia - Université de Nice Sophia Antipolis

///|
/// Analytic engine for partial-time barrier options using Haug's formulae.
pub struct AnalyticPartialTimeBarrierOptionEngine {
  priv engine : @valuation.GenericEngine[
    @options.PartialTimeBarrierOptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
}

///|
pub fn AnalyticPartialTimeBarrierOptionEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
) -> AnalyticPartialTimeBarrierOptionEngine raise @base.QlError {
  let engine = @valuation.GenericEngine::new(
    @options.PartialTimeBarrierOptionArguments::new(),
    @instruments.OneAssetOptionResults::new(),
  )
  @observe.Observable::node(engine).register_with(
    @observe.Observable::node(process),
  )
  { engine, process, }
}

///|
fn partial_time_barrier_value(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.PartialTimeBarrierOptionArguments,
) -> Double raise {
  let payoff = match arguments.payoff {
    Some(value) =>
      match @instruments.as_striked_type_payoff(value) {
        Some(value) if value.payoff_kind() == @instruments.PlainVanilla => value
        _ => @base.ql_fail("non-plain payoff given")
      }
    None => @base.ql_fail("non-plain payoff given")
  }
  let strike = payoff.strike()
  @base.ql_require(strike > 0.0, "strike must be positive")
  let spot = @quotes.Quote::value(process.state_variable().get())
  @base.ql_require(spot > 0.0, "negative or null underlying given")
  let exercise = match arguments.exercise {
    Some(value) => value
    None => @base.ql_fail("null exercise given")
  }
  let expiry = @valuation.Exercise::last_date(exercise)
  let cover_date = match arguments.cover_event_date {
    Some(value) => value
    None => @base.ql_fail("no cover event date given")
  }
  let residual = @processes.StochasticProcess1D::time(process, expiry)
  let cover = @processes.StochasticProcess1D::time(process, cover_date)
  let barrier = arguments.barrier.unwrap_or(0.0)
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let r = @yield.YieldTermStructure::zero_rate(
    risk_free,
    residual,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    dividend,
    residual,
    @curvebase.Continuous,
  ).rate()
  if @instruments.TypePayoff::option_type(payoff) == Put {
    let spot_squared = spot * spot
    let call_strike = spot_squared / strike
    let call_payoff = @instruments.PlainVanillaPayoff::new(Call, call_strike)
    let symmetric_arguments = {
      ..arguments,
      barrier_type: Some(
        symmetric_barrier_type(
          arguments.barrier_type.unwrap_or(@instruments.DownOut),
        ),
      ),
      barrier: Some(spot_squared / barrier),
      payoff: Some(call_payoff),
    }
    let symmetric_process = @equity.GeneralizedBlackScholesProcess::new(
      process.state_variable(),
      process.risk_free_rate(),
      process.dividend_yield(),
      process.black_volatility(),
    )
    strike /
    spot *
    partial_time_barrier_call_value(
      symmetric_process, symmetric_arguments, call_payoff, expiry, residual, cover,
    )
  } else {
    partial_time_barrier_call_value(
      process, arguments, payoff, expiry, residual, cover,
    )
  }
}

///|
fn symmetric_barrier_type(
  barrier_type : @instruments.Barrier,
) -> @instruments.Barrier {
  match barrier_type {
    UpIn => DownIn
    DownIn => UpIn
    UpOut => DownOut
    DownOut => UpOut
  }
}

///|
fn partial_time_barrier_call_value(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.PartialTimeBarrierOptionArguments,
  payoff : &@instruments.StrikedTypePayoff,
  expiry : @time.Date,
  residual : Double,
  cover : Double,
) -> Double raise {
  let barrier_type = arguments.barrier_type.unwrap_or(@instruments.DownOut)
  let range = arguments.barrier_range.unwrap_or(@options.Start)
  let barrier = arguments.barrier.unwrap_or(0.0)
  let strike = payoff.strike()
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let r = @yield.YieldTermStructure::zero_rate(
    risk_free,
    residual,
    @curvebase.Continuous,
  ).rate()
  let q = @yield.YieldTermStructure::zero_rate(
    dividend,
    residual,
    @curvebase.Continuous,
  ).rate()
  match barrier_type {
    DownOut =>
      match range {
        Start =>
          partial_time_ca(
            process, arguments, 1.0, barrier, strike, r, q, residual, cover,
          )
        EndB1 =>
          partial_time_cob1(
            process, arguments, barrier, strike, r, q, residual, cover,
          )
        EndB2 =>
          partial_time_cob2(
            process,
            arguments,
            DownOut,
            barrier,
            strike,
            r,
            q,
            residual,
            cover,
          )
      }
    DownIn =>
      match range {
        Start =>
          partial_time_vanilla(process, payoff, expiry) -
          partial_time_ca(
            process, arguments, 1.0, barrier, strike, r, q, residual, cover,
          )
        EndB1 | EndB2 =>
          @base.ql_fail(
            "Down-and-in partial-time end barrier is not implemented",
          )
      }
    UpOut =>
      match range {
        Start =>
          partial_time_ca(
            process, arguments, -1.0, barrier, strike, r, q, residual, cover,
          )
        EndB1 =>
          partial_time_cob1(
            process, arguments, barrier, strike, r, q, residual, cover,
          )
        EndB2 =>
          partial_time_cob2(
            process,
            arguments,
            UpOut,
            barrier,
            strike,
            r,
            q,
            residual,
            cover,
          )
      }
    UpIn =>
      match range {
        Start =>
          partial_time_vanilla(process, payoff, expiry) -
          partial_time_ca(
            process, arguments, -1.0, barrier, strike, r, q, residual, cover,
          )
        EndB1 | EndB2 =>
          @base.ql_fail("Up-and-in partial-time end barrier is not implemented")
      }
  }
}

///|
fn partial_time_vanilla(
  process : @equity.GeneralizedBlackScholesProcess,
  payoff : &@instruments.StrikedTypePayoff,
  expiry : @time.Date,
) -> Double raise {
  let spot = @quotes.Quote::value(process.state_variable().get())
  let risk_free = process.risk_free_rate().get()
  let dividend = process.dividend_yield().get()
  let volatility = process.black_volatility().get()
  let risk_discount = @yield.YieldTermStructure::discount(risk_free, expiry)
  let dividend_discount = @yield.YieldTermStructure::discount(dividend, expiry)
  let variance = @equityfx.BlackVolTermStructure::black_variance(
    volatility,
    expiry,
    payoff.strike(),
  )
  let growth = dividend_discount / risk_discount
  let calculator = @formulas.BlackScholesCalculator::from_payoff(
    payoff,
    spot,
    growth,
    variance.sqrt(),
    risk_discount,
  )
  calculator.value()
}

///|
fn partial_time_ca(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.PartialTimeBarrierOptionArguments,
  eta : Double,
  barrier : Double,
  strike : Double,
  r : Double,
  q : Double,
  residual : Double,
  cover : Double,
) -> Double raise @base.QlError {
  let b = r - q
  let rho = (cover / residual).sqrt()
  let spot = @quotes.Quote::value(process.state_variable().get())
  let mu = partial_time_mu(process, strike, b, cover)
  let e1 = partial_time_e1(process, barrier, strike, b, cover)
  let e2 = e1 - partial_time_volatility(process, cover, strike) * cover.sqrt()
  let e3 = e1 +
    2.0 *
    @math.ln(barrier / spot) /
    (partial_time_volatility(process, cover, strike) * cover.sqrt())
  let e4 = e3 - partial_time_volatility(process, cover, strike) * cover.sqrt()
  let hsmu = partial_time_hs(spot, barrier, 2.0 * mu)
  let hsmu1 = partial_time_hs(spot, barrier, 2.0 * (mu + 1.0))
  let first = spot * @math.exp((b - r) * residual)
  let call = partial_time_m(
      process,
      partial_time_d1(process, strike, b, residual),
      eta * e1,
      eta * rho,
    ) -
    hsmu1 *
    partial_time_m(
      process,
      partial_time_f1(process, barrier, strike, b, residual),
      eta * e3,
      eta * rho,
    )
  let put = partial_time_m(
      process,
      partial_time_d2(process, strike, b, residual),
      eta * e2,
      eta * rho,
    ) -
    hsmu *
    partial_time_m(
      process,
      partial_time_f2(process, barrier, strike, b, residual),
      eta * e4,
      eta * rho,
    )
  first * call - strike * @math.exp(-r * residual) * put
}

///|
fn partial_time_cob1(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.PartialTimeBarrierOptionArguments,
  barrier : Double,
  strike : Double,
  r : Double,
  q : Double,
  residual : Double,
  cover : Double,
) -> Double raise @base.QlError {
  let b = r - q
  let spot = @quotes.Quote::value(process.state_variable().get())
  let mu = partial_time_mu(process, strike, b, cover)
  let g1 = partial_time_g1(process, barrier, strike, b, residual)
  let g2 = g1 -
    partial_time_volatility(process, residual, strike) * residual.sqrt()
  let g3 = g1 +
    2.0 *
    @math.ln(barrier / spot) /
    (partial_time_volatility(process, residual, strike) * residual.sqrt())
  let g4 = g3 -
    partial_time_volatility(process, residual, strike) * residual.sqrt()
  let e1 = partial_time_e1(process, barrier, strike, b, cover)
  let e2 = e1 - partial_time_volatility(process, cover, strike) * cover.sqrt()
  let e3 = e1 +
    2.0 *
    @math.ln(barrier / spot) /
    (partial_time_volatility(process, cover, strike) * cover.sqrt())
  let e4 = e3 - partial_time_volatility(process, cover, strike) * cover.sqrt()
  let rho = (cover / residual).sqrt()
  let hsmu = partial_time_hs(spot, barrier, 2.0 * mu)
  let hsmu1 = partial_time_hs(spot, barrier, 2.0 * (mu + 1.0))
  let s1 = spot * @math.exp((b - r) * residual)
  let x1 = strike * @math.exp(-r * residual)
  if strike > barrier {
    s1 *
    (
      partial_time_m(
        process,
        partial_time_d1(process, strike, b, residual),
        e1,
        rho,
      ) -
      hsmu1 *
      partial_time_m(
        process,
        partial_time_f1(process, barrier, strike, b, residual),
        -e3,
        -rho,
      )
    ) -
    x1 *
    (
      partial_time_m(
        process,
        partial_time_d2(process, strike, b, residual),
        e2,
        rho,
      ) -
      hsmu *
      partial_time_m(
        process,
        partial_time_f2(process, barrier, strike, b, residual),
        -e4,
        -rho,
      )
    )
  } else {
    s1 *
    (
      partial_time_m(process, -g1, -e1, rho) -
      hsmu1 * partial_time_m(process, -g3, e3, -rho)
    ) -
    x1 *
    (
      partial_time_m(process, -g2, -e2, rho) -
      hsmu * partial_time_m(process, -g4, e4, -rho)
    ) -
    s1 *
    (
      partial_time_m(
        process,
        -partial_time_d1(process, strike, b, residual),
        -e1,
        rho,
      ) -
      hsmu1 *
      partial_time_m(
        process,
        -partial_time_f1(process, barrier, strike, b, residual),
        e3,
        -rho,
      )
    ) +
    x1 *
    (
      partial_time_m(
        process,
        -partial_time_d2(process, strike, b, residual),
        -e2,
        rho,
      ) -
      hsmu *
      partial_time_m(
        process,
        -partial_time_f2(process, barrier, strike, b, residual),
        e4,
        -rho,
      )
    ) +
    s1 *
    (
      partial_time_m(process, g1, e1, rho) -
      hsmu1 * partial_time_m(process, g3, -e3, -rho)
    ) -
    x1 *
    (
      partial_time_m(process, g2, e2, rho) -
      hsmu * partial_time_m(process, g4, -e4, -rho)
    )
  }
}

///|
fn partial_time_cob2(
  process : @equity.GeneralizedBlackScholesProcess,
  arguments : @options.PartialTimeBarrierOptionArguments,
  barrier_type : @instruments.Barrier,
  barrier : Double,
  strike : Double,
  r : Double,
  q : Double,
  residual : Double,
  cover : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    strike < barrier,
    "case of strike>barrier is not implemented for OutEnd B2 type",
  )
  let b = r - q
  let spot = @quotes.Quote::value(process.state_variable().get())
  let mu = partial_time_mu(process, strike, b, cover)
  let g1 = partial_time_g1(process, barrier, strike, b, residual)
  let g2 = g1 -
    partial_time_volatility(process, residual, strike) * residual.sqrt()
  let g3 = g1 +
    2.0 *
    @math.ln(barrier / spot) /
    (partial_time_volatility(process, residual, strike) * residual.sqrt())
  let g4 = g3 -
    partial_time_volatility(process, residual, strike) * residual.sqrt()
  let e1 = partial_time_e1(process, barrier, strike, b, cover)
  let e2 = e1 - partial_time_volatility(process, cover, strike) * cover.sqrt()
  let e3 = e1 +
    2.0 *
    @math.ln(barrier / spot) /
    (partial_time_volatility(process, cover, strike) * cover.sqrt())
  let e4 = e3 - partial_time_volatility(process, cover, strike) * cover.sqrt()
  let rho = (cover / residual).sqrt()
  let hsmu = partial_time_hs(spot, barrier, 2.0 * mu)
  let hsmu1 = partial_time_hs(spot, barrier, 2.0 * (mu + 1.0))
  let s1 = spot * @math.exp((b - r) * residual)
  let x1 = strike * @math.exp(-r * residual)
  match barrier_type {
    DownOut =>
      s1 *
      (
        partial_time_m(process, g1, e1, rho) -
        hsmu1 * partial_time_m(process, g3, -e3, -rho)
      ) -
      x1 *
      (
        partial_time_m(process, g2, e2, rho) -
        hsmu * partial_time_m(process, g4, -e4, -rho)
      )
    UpOut =>
      s1 *
      (
        partial_time_m(process, -g1, -e1, rho) -
        hsmu1 * partial_time_m(process, -g3, e3, -rho)
      ) -
      x1 *
      (
        partial_time_m(process, -g2, -e2, rho) -
        hsmu * partial_time_m(process, -g4, e4, -rho)
      ) -
      s1 *
      (
        partial_time_m(
          process,
          -partial_time_d1(process, strike, b, residual),
          -e1,
          rho,
        ) -
        hsmu1 *
        partial_time_m(
          process,
          e3,
          -partial_time_f1(process, barrier, strike, b, residual),
          -rho,
        )
      ) +
      x1 *
      (
        partial_time_m(
          process,
          -partial_time_d2(process, strike, b, residual),
          -e2,
          rho,
        ) -
        hsmu *
        partial_time_m(
          process,
          e4,
          -partial_time_f2(process, barrier, strike, b, residual),
          -rho,
        )
      )
    _ => @base.ql_fail("invalid barrier type")
  }
}

///|
fn partial_time_volatility(
  process : @equity.GeneralizedBlackScholesProcess,
  time : Double,
  strike : Double,
) -> Double raise @base.QlError {
  @equityfx.BlackVolTermStructure::black_vol_time(
    process.black_volatility().get(),
    time,
    strike,
  )
}

///|
fn partial_time_m(
  _process : @equity.GeneralizedBlackScholesProcess,
  a : Double,
  b : Double,
  rho : Double,
) -> Double raise @base.QlError {
  @integrals.BivariateCumulativeNormalDistributionDr78::call(
    @integrals.BivariateCumulativeNormalDistributionDr78::new(rho),
    a,
    b,
  )
}

///|
fn partial_time_mu(
  process : @equity.GeneralizedBlackScholesProcess,
  strike : Double,
  b : Double,
  cover : Double,
) -> Double raise @base.QlError {
  let volatility = partial_time_volatility(process, cover, strike)
  (b - volatility * volatility / 2.0) / (volatility * volatility)
}

///|
fn partial_time_d1(
  process : @equity.GeneralizedBlackScholesProcess,
  strike : Double,
  b : Double,
  residual : Double,
) -> Double raise @base.QlError {
  let volatility = partial_time_volatility(process, residual, strike)
  (
    @math.ln(@quotes.Quote::value(process.state_variable().get()) / strike) +
    (b + volatility * volatility / 2.0) * residual
  ) /
  (residual.sqrt() * volatility)
}

///|
fn partial_time_d2(
  process : @equity.GeneralizedBlackScholesProcess,
  strike : Double,
  b : Double,
  residual : Double,
) -> Double raise @base.QlError {
  partial_time_d1(process, strike, b, residual) -
  partial_time_volatility(process, residual, strike) * residual.sqrt()
}

///|
fn partial_time_e1(
  process : @equity.GeneralizedBlackScholesProcess,
  barrier : Double,
  strike : Double,
  b : Double,
  cover : Double,
) -> Double raise @base.QlError {
  let volatility = partial_time_volatility(process, cover, strike)
  (
    @math.ln(@quotes.Quote::value(process.state_variable().get()) / barrier) +
    (b + volatility * volatility / 2.0) * cover
  ) /
  (cover.sqrt() * volatility)
}

///|
fn partial_time_f1(
  process : @equity.GeneralizedBlackScholesProcess,
  barrier : Double,
  strike : Double,
  b : Double,
  residual : Double,
) -> Double raise @base.QlError {
  let spot = @quotes.Quote::value(process.state_variable().get())
  let volatility = partial_time_volatility(process, residual, strike)
  (
    @math.ln(spot / strike) +
    2.0 * @math.ln(barrier / spot) +
    (b + volatility * volatility / 2.0) * residual
  ) /
  (volatility * residual.sqrt())
}

///|
fn partial_time_f2(
  process : @equity.GeneralizedBlackScholesProcess,
  barrier : Double,
  strike : Double,
  b : Double,
  residual : Double,
) -> Double raise @base.QlError {
  partial_time_f1(process, barrier, strike, b, residual) -
  partial_time_volatility(process, residual, strike) * residual.sqrt()
}

///|
fn partial_time_g1(
  process : @equity.GeneralizedBlackScholesProcess,
  barrier : Double,
  strike : Double,
  b : Double,
  residual : Double,
) -> Double raise @base.QlError {
  let volatility = partial_time_volatility(process, residual, strike)
  (
    @math.ln(@quotes.Quote::value(process.state_variable().get()) / barrier) +
    (b + volatility * volatility / 2.0) * residual
  ) /
  (residual.sqrt() * volatility)
}

///|
fn partial_time_hs(spot : Double, barrier : Double, power : Double) -> Double {
  @math.pow(barrier / spot, power)
}

///|
pub fn AnalyticPartialTimeBarrierOptionEngine::calculate(
  self : AnalyticPartialTimeBarrierOptionEngine,
) -> Unit raise {
  let arguments = @valuation.GenericEngine::get_arguments(self.engine)
  let value = partial_time_barrier_value(self.process, arguments)
  let results = @valuation.GenericEngine::get_results(self.engine)
  results.instrument_results.set_values(value~)
}

///|
pub impl @observe.Observable for AnalyticPartialTimeBarrierOptionEngine with fn node(
  self,
) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPartialTimeBarrierOptionEngine with fn reset(
  self,
) {
  @valuation.GenericEngine::reset(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for AnalyticPartialTimeBarrierOptionEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @options.PartialTimeBarrierOptionEngine for AnalyticPartialTimeBarrierOptionEngine with fn core(
  self,
) {
  self.engine
}
