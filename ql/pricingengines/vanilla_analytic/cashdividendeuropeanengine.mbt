// Ported from QuantLib v1.44 ql/pricingengines/vanilla/cashdividendeuropeanengine.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/cashdividendeuropeanengine.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2025 Klaus Spanderen

///|
/// Treatment of scheduled cash dividends in European option pricing.
pub(all) enum CashDividendModel {
  Spot
  Escrowed
}

///|
/// Semi-analytic pricing engine for European options with cash dividends.
pub struct CashDividendEuropeanEngine {
  priv engine : @valuation.GenericEngine[
    @valuation.OptionArguments,
    @instruments.OneAssetOptionResults,
  ]
  priv process : @equity.GeneralizedBlackScholesProcess
  priv dividends : @instruments.DividendSchedule
  priv cash_dividend_model : CashDividendModel
}

///|
pub fn CashDividendEuropeanEngine::new(
  process : @equity.GeneralizedBlackScholesProcess,
  dividends : @instruments.DividendSchedule,
  cash_dividend_model~ : CashDividendModel = Spot,
) -> Self raise @base.QlError {
  let engine = new_european_engine(process)
  { engine, process, dividends: dividends.copy(), cash_dividend_model, }
}

///|
pub fn CashDividendEuropeanEngine::calculate(self : Self) -> Unit raise {
  let results = self.engine.get_results().instrument_results
  let value = self.calculate_value()
  results.set_values(
    value~,
    error_estimate?=results.error_estimate,
    valuation_date?=results.valuation_date,
  )
}

///|
fn CashDividendEuropeanEngine::calculate_value(self : Self) -> Double raise {
  let arguments = self.engine.get_arguments()
  let exercise = match arguments.exercise {
    Some(exercise) => exercise.as_european_exercise()
    None => None
  }
  guard exercise is Some(exercise) else {
    @base.ql_fail("not an European option")
  }
  let payoff = match arguments.payoff {
    Some(payoff) => @instruments.as_plain_vanilla_payoff(payoff)
    None => None
  }
  guard payoff is Some(payoff) else {
    @base.ql_fail("non-striked payoff given")
  }
  let strike = @instruments.StrikedTypePayoff::strike(payoff)
  let option_type = @instruments.TypePayoff::option_type(payoff)
  let risk_free = self.process.risk_free_rate().get()
  let dividend_yield_handle = self.process.dividend_yield()
  let settlement_date = @curvebase.TermStructure::reference_date(risk_free)
  let maturity_date = @valuation.Exercise::last_date(exercise)
  let maturity = @processes.StochasticProcess1D::time(
    self.process,
    maturity_date,
  )

  let dividends : @instruments.DividendSchedule = []
  for dividend in self.dividends {
    let date = @observe.Event::date(dividend)
    if date >= settlement_date &&
      date <= maturity_date &&
      @core.CashFlow::amount(dividend) > 0.0 {
      dividends.push(dividend)
    }
  }
  dividends.sort_by((left, right) => {
    Compare::compare(@observe.Event::date(left), @observe.Event::date(right))
  })

  if self.cash_dividend_model is Escrowed ||
    (
      dividends.length() == 1 &&
      @observe.Event::date(dividends[0]) == settlement_date
    ) {
    let option = @options.VanillaOption::new(payoff, exercise)
    option.set_pricing_engine(
      AnalyticDividendEuropeanEngine::new(self.process, self.dividends),
    )
    return @valuation.Instrument::npv(option)
  }

  let underlyings = dividends.copy()
  let last_index = underlyings.length() - 1
  if last_index >= 0 &&
    @observe.Event::date(underlyings[last_index]) == maturity_date {
    underlyings[last_index] = @core.FixedDividend::new(
      @core.CashFlow::amount(underlyings[last_index]) + strike,
      maturity_date,
    )
  } else {
    underlyings.push(@core.FixedDividend::new(strike, maturity_date))
  }

  if underlyings.length() == 1 {
    let adjusted_payoff = @instruments.PlainVanillaPayoff::new(
      option_type,
      @core.CashFlow::amount(underlyings[0]),
    )
    let option = @options.VanillaOption::new(adjusted_payoff, exercise)
    option.set_pricing_engine(AnalyticEuropeanEngine::new(self.process))
    return @valuation.Instrument::npv(option)
  }

  let volatility = self.process.black_volatility().get()
  let vol_ref_date = @curvebase.TermStructure::reference_date(volatility)
  let vol_day_counter = @curvebase.TermStructure::day_counter(volatility)
  let rate_day_counter = @curvebase.TermStructure::day_counter(risk_free)
  let zero_rate = @observe.Handle::new(fn(curve : &@yield.YieldTermStructure) {
    @observe.Observable::node(curve)
  })
  zero_rate.link_to(
    Some(@yield.FlatForward::with_rate(settlement_date, 0.0, rate_day_counter)),
  )

  // Each basket component matches the carry and variance at its payment date.
  let processes = []
  for dividend in underlyings {
    let date = @observe.Event::date(dividend)
    let r_mod = @math.ln(risk_free.discount(date)) / maturity
    let q_mod = @math.ln(dividend_yield_handle.get().discount(date)) / maturity
    let component_yield = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    component_yield.link_to(
      Some(
        @yield.FlatForward::with_rate(
          settlement_date,
          q_mod - r_mod,
          rate_day_counter,
        ),
      ),
    )
    let component_volatility = @observe.Handle::new(fn(
      curve : &@equityfx.BlackVolTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    component_volatility.link_to(
      Some(
        @equityfx.BlackConstantVol::with_reference_date_quote(
          vol_ref_date,
          @curvebase.TermStructure::calendar(volatility),
          @quotes.make_quote_handle(
            (volatility.black_variance(date, strike) / maturity).sqrt(),
          ),
          vol_day_counter,
        ),
      ),
    )
    processes.push(
      @equity.GeneralizedBlackScholesProcess::new(
        @quotes.make_quote_handle(@core.CashFlow::amount(dividend)),
        component_yield,
        zero_rate,
        component_volatility,
      ),
    )
  }

  let size = underlyings.length()
  let variances = @linear_algebra.QlArray::new(size)
  for i in 0..<size {
    variances.set(
      i,
      volatility.black_variance(@observe.Event::date(underlyings[i]), strike),
    )
  }
  let correlation = @linear_algebra.Matrix::new(size, size)
  for i in 0..<size {
    correlation.set((i, i), 1.0)
    for j in 0..<i {
      let rho = if variances[j] > @base.QL_EPSILON {
        variances[j] / (variances[i] * variances[j]).sqrt()
      } else {
        @base.QL_EPSILON
      }
      correlation.set((i, j), rho)
      correlation.set((j, i), rho)
    }
  }

  let basket_payoff = @options.AverageBasketPayoff::new(
    @instruments.PlainVanillaPayoff::new(
      Put,
      @processes.StochasticProcess1D::x0(self.process),
    ),
    @linear_algebra.QlArray::new(size, fill=1.0),
  )
  let basket = @options.BasketOption::new(
    basket_payoff,
    @valuation.EuropeanExercise::new(maturity_date),
  )
  basket.set_pricing_engine(
    @basket.ChoiBasketEngine::new(
      processes,
      correlation,
      lambda=10.0,
      max_nr_integration_steps=2000,
      calc_fwd_delta=false,
      control_variate=true,
    ),
  )

  let dividend_yield = dividend_yield_handle.get()
  if option_type == Call {
    @valuation.Instrument::npv(basket) * dividend_yield.discount(maturity_date)
  } else {
    let mut discounted_dividends = 0.0
    for dividend in dividends {
      let date = @observe.Event::date(dividend)
      discounted_dividends += @core.CashFlow::amount(dividend) *
        risk_free.discount(date) /
        dividend_yield.discount(date)
    }
    let forward = (
        @processes.StochasticProcess1D::x0(self.process) - discounted_dividends
      ) *
      dividend_yield.discount(maturity_date) /
      risk_free.discount(maturity_date)
    @valuation.Instrument::npv(basket) * dividend_yield.discount(maturity_date) -
    (forward - strike) * risk_free.discount(maturity_date)
  }
}

///|
pub impl @observe.Observable for CashDividendEuropeanEngine with fn node(self) {
  @observe.Observable::node(self.engine)
}

///|
pub impl @valuation.AbstractPricingEngine for CashDividendEuropeanEngine with fn reset(
  self,
) {
  self.engine.reset()
}

///|
pub impl @valuation.AbstractPricingEngine for CashDividendEuropeanEngine with fn calculate(
  self,
) raise {
  self.calculate()
}

///|
pub impl @instruments.OneAssetOptionEngine for CashDividendEuropeanEngine with fn core(
  self,
) {
  self.engine
}

///|
pub impl @valuation.AbstractPricingEngine for CashDividendEuropeanEngine with fn publish_self(
  self,
) {
  @instruments.publish_one_asset_option_engine(self)
}
