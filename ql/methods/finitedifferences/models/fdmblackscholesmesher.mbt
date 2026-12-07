// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmblackscholesmesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmblackscholesmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Klaus Spanderen

///|
/// Builds a one-dimensional log-price grid for a Black-Scholes process.
pub struct FdmBlackScholesMesher {
  priv base_ : @grid.Fdm1dMesherBase
}

///|
pub fn[P : FdmBlackScholesProcess + @processes.StochasticProcess1D] FdmBlackScholesMesher::new(
  size : Int32,
  process : P,
  maturity : Double,
  strike : Double,
  x_min_constraint~ : Double = @base.null(),
  x_max_constraint~ : Double = @base.null(),
  eps~ : Double = 0.0001,
  scale_factor~ : Double = 1.5,
  c_point~ : (Double, Double) = (@base.null(), @base.null()),
  dividend_schedule~ : ArrayView[&@core.Dividend] = [],
  fdm_quanto_helper~ : FdmQuantoHelper? = None,
  spot_adjustment~ : Double = 0.0,
) -> FdmBlackScholesMesher raise {
  let spot = FdmBlackScholesProcess::x0(process)
  @base.ql_require(spot > 0.0, "negative or null underlying given")

  let intermediate_steps : Array[(Double, Double)] = []
  for dividend in dividend_schedule {
    let time = @processes.StochasticProcess1D::time(process, dividend.date())
    if time <= maturity && time >= 0.0 {
      intermediate_steps.push((time, @core.CashFlow::amount(dividend)))
    }
  }

  let intermediate_time_steps = if (24.0 * maturity).to_int() < 2 {
    2
  } else {
    (24.0 * maturity).to_int()
  }
  for i in 0..<intermediate_time_steps {
    intermediate_steps.push(
      (
        (i + 1).to_double() * (maturity / intermediate_time_steps.to_double()),
        0.0,
      ),
    )
  }
  intermediate_steps.sort_by((left, right) => {
    if left.0 < right.0 {
      -1
    } else if left.0 > right.0 {
      1
    } else if left.1 < right.1 {
      -1
    } else if left.1 > right.1 {
      1
    } else {
      0
    }
  })

  let risk_free = FdmBlackScholesProcess::risk_free_rate(process)
  let dividend_yield = match fdm_quanto_helper {
    Some(helper) => {
      let foreign_rate_handle : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
          @observe.Observable::node(structure)
        },
      )
      foreign_rate_handle.link_to(Some(helper.f_ts()))
      let fx_vol_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
          @observe.Observable::node(structure)
        },
      )
      fx_vol_handle.link_to(Some(helper.fx_vol_ts()))
      let quanto_yield : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(structure => {
          @observe.Observable::node(structure)
        },
      )
      let quanto_structure = @quanto.QuantoTermStructure::new(
        FdmBlackScholesProcess::dividend_yield(process),
        risk_free,
        foreign_rate_handle,
        FdmBlackScholesProcess::black_volatility(process),
        strike,
        fx_vol_handle,
        helper.exch_rate_atm_level(),
        helper.equity_fx_correlation(),
      )
      quanto_yield.link_to(Some(quanto_structure))
      quanto_yield
    }
    None => FdmBlackScholesProcess::dividend_yield(process)
  }

  let mut last_dividend_time = 0.0
  let mut forward = spot + spot_adjustment
  let mut min_forward = forward
  let mut max_forward = forward
  for step in intermediate_steps {
    let time = step.0
    forward = forward /
      @yield.YieldTermStructure::discount_time(risk_free.get(), time) *
      @yield.YieldTermStructure::discount_time(
        risk_free.get(),
        last_dividend_time,
      ) *
      @yield.YieldTermStructure::discount_time(dividend_yield.get(), time) /
      @yield.YieldTermStructure::discount_time(
        dividend_yield.get(),
        last_dividend_time,
      )
    min_forward = if min_forward < forward { min_forward } else { forward }
    max_forward = if max_forward > forward { max_forward } else { forward }

    forward = forward - step.1
    min_forward = if min_forward < forward { min_forward } else { forward }
    max_forward = if max_forward > forward { max_forward } else { forward }
    last_dividend_time = time
  }

  let inverse_epsilon = @distributions.InverseCumulativeNormal::standard_value(
    1.0 - eps,
  )
  let sigma_sqrt_t = @equityfx.BlackVolTermStructure::black_vol_time(
      FdmBlackScholesProcess::black_volatility(process).get(),
      maturity,
      strike,
    ) *
    maturity.sqrt()
  let mut x_min = @math.ln(min_forward) -
    sigma_sqrt_t * inverse_epsilon * scale_factor
  let mut x_max = @math.ln(max_forward) +
    sigma_sqrt_t * inverse_epsilon * scale_factor
  if !@base.is_null(x_min_constraint) {
    x_min = x_min_constraint
  }
  if !@base.is_null(x_max_constraint) {
    x_max = x_max_constraint
  }

  let base = @grid.Fdm1dMesherBase::new(size)
  if !@base.is_null(c_point.0) &&
    @math.ln(c_point.0) >= x_min &&
    @math.ln(c_point.0) <= x_max {
    let helper = @grid.Concentrating1dMesher::new(
      x_min,
      x_max,
      size,
      c_point=@math.ln(c_point.0),
      density=c_point.1,
    )
    for i in 0..<size {
      base.set_location(i, @grid.Fdm1dMesher::location(helper, i))
      base.set_dplus(i, @grid.Fdm1dMesher::dplus(helper, i))
      base.set_dminus(i, @grid.Fdm1dMesher::dminus(helper, i))
    }
  } else {
    let helper = @grid.Uniform1dMesher::new(x_min, x_max, size)
    for i in 0..<size {
      base.set_location(i, @grid.Fdm1dMesher::location(helper, i))
      base.set_dplus(i, @grid.Fdm1dMesher::dplus(helper, i))
      base.set_dminus(i, @grid.Fdm1dMesher::dminus(helper, i))
    }
  }
  { base_: base, }
}

///|
/// Creates a Black-Scholes process from spot, yield curves, and constant volatility.
pub fn FdmBlackScholesMesher::processHelper(
  s0 : @observe.Handle[&@quotes.Quote],
  r_ts : @observe.Handle[&@yield.YieldTermStructure],
  q_ts : @observe.Handle[&@yield.YieldTermStructure],
  vol : Double,
) -> @equity.GeneralizedBlackScholesProcess raise {
  let risk_free_curve = r_ts.get()
  let volatility = @equityfx.BlackConstantVol::new(
    @curvebase.TermStructure::reference_date(risk_free_curve),
    @time.Calendar::new(),
    vol,
    @curvebase.TermStructure::day_counter(risk_free_curve),
  )
  let volatility_handle : @observe.Handle[&@equityfx.BlackVolTermStructure] = @observe.Handle::new(structure => {
      @observe.Observable::node(structure)
    },
  )
  volatility_handle.link_to(Some(volatility))
  @equity.GeneralizedBlackScholesProcess::new(s0, q_ts, r_ts, volatility_handle)
}

///|
pub impl @grid.Fdm1dMesher for FdmBlackScholesMesher with fn base(self) {
  self.base_
}

///|
pub extend FdmBlackScholesMesher with @grid.Fdm1dMesher::{
  size,
  dplus,
  dminus,
  location,
  locations,
}
