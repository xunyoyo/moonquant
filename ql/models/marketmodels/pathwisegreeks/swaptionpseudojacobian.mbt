// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/swaptionpseudojacobian.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/pathwisegreeks/swaptionpseudojacobian.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Mark Joshi

///|
/// Sensitivities of swaption variance and implied volatility to model pseudo-roots.
pub struct SwaptionPseudoDerivative {
  priv variance_derivatives : Array[@linear_algebra.Matrix]
  priv volatility_derivatives : Array[@linear_algebra.Matrix]
  priv implied_volatility : Double
  priv expiry : Double
  priv variance : Double
}

///|
pub fn SwaptionPseudoDerivative::new(
  input_model : &@marketmodels.MarketModel,
  start_index : Int32,
  end_index : Int32,
) -> Self raise @base.QlError {
  let evolution = input_model.evolution()
  let rate_times = evolution.rate_times()
  let initial_rates = input_model.initial_rates()
  // Invalid iterator ranges in the C++ constructor become QlError (D0317/D0361).
  @base.ql_require(
    start_index >= 0 &&
    start_index < end_index &&
    end_index < rate_times.length() &&
    end_index <= initial_rates.length(),
    "invalid swaption pseudo derivative rate range [\{start_index}, \{end_index})",
  )
  let sub_rate_times = rate_times[start_index:end_index + 1]
  let curve = @curvestates.LMMCurveState::new(sub_rate_times)
  curve.set_on_forward_rates(initial_rates[start_index:end_index])
  let displacements = input_model.displacements()
  @base.ql_require(
    !displacements.is_empty(),
    "swaption pseudo derivative requires the model's first displacement",
  )
  // QuantLib v1.44 passes displacements()[0] to the sub-curve's Zed matrix.
  let zed = @curvestates.coterminal_swap_zed_matrix(curve, displacements[0])
  let factors = input_model.number_of_factors()
  let steps = evolution.number_of_steps()
  let first_alive = evolution.first_alive_rate()

  let mut variance = 0.0
  let mut stop_index = 0
  while stop_index < steps && first_alive[stop_index] <= start_index {
    let pseudo = input_model.pseudo_root(stop_index)
    let mut step_variance = 0.0
    for j in start_index..<end_index {
      for k in start_index..<end_index {
        for f in 0..<factors {
          step_variance += zed[(0, j - start_index)] *
            pseudo[(j, f)] *
            pseudo[(k, f)] *
            zed[(0, k - start_index)]
        }
      }
    }
    variance += step_variance
    stop_index += 1
  }

  let expiry = sub_rate_times[0]
  let implied_volatility = (variance / expiry).sqrt()
  let scale = 0.5 * (1.0 / expiry) / implied_volatility
  let rates = evolution.number_of_rates()
  let variance_derivatives = []
  let volatility_derivatives = []
  for step in 0..<stop_index {
    let pseudo = input_model.pseudo_root(step)
    let derivative = @linear_algebra.Matrix::new(rates, factors)
    for rate in start_index..<end_index {
      for f in 0..<factors {
        let mut sum = 0.0
        for other_rate in start_index..<end_index {
          sum += zed[(0, other_rate - start_index)] * pseudo[(other_rate, f)]
        }
        sum *= 2.0 * zed[(0, rate - start_index)]
        derivative[(rate, f)] = sum
      }
    }
    variance_derivatives.push(derivative.copy())
    for rate in start_index..<end_index {
      for f in 0..<factors {
        derivative[(rate, f)] *= scale
      }
    }
    volatility_derivatives.push(derivative)
  }
  let zero = @linear_algebra.Matrix::new(rates, factors)
  for _ in stop_index..<steps {
    variance_derivatives.push(zero)
    volatility_derivatives.push(zero)
  }
  {
    variance_derivatives,
    volatility_derivatives,
    implied_volatility,
    expiry,
    variance,
  }
}

///|
pub fn SwaptionPseudoDerivative::variance_derivative(
  self : Self,
  step : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  pseudo_derivative_at(self.variance_derivatives, step)
}

///|
pub fn SwaptionPseudoDerivative::volatility_derivative(
  self : Self,
  step : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  pseudo_derivative_at(self.volatility_derivatives, step)
}

///|
pub fn SwaptionPseudoDerivative::implied_volatility(self : Self) -> Double {
  self.implied_volatility
}

///|
pub fn SwaptionPseudoDerivative::variance(self : Self) -> Double {
  self.variance
}

///|
pub fn SwaptionPseudoDerivative::expiry(self : Self) -> Double {
  self.expiry
}

///|
fn pseudo_derivative_at(
  derivatives : Array[@linear_algebra.Matrix],
  step : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  // D0317/D0361: report a QlError for C++'s undefined out-of-range access.
  @base.ql_require(
    step >= 0 && step < derivatives.length(),
    "pseudo derivative step \{step} out of range for \{derivatives.length()} steps",
  )
  // K0033: return a copy of the C++ const Matrix&.
  derivatives[step].copy()
}

///|
priv struct QuickCap {
  strike : Double
  annuities : Array[Double]
  current_rates : Array[Double]
  expiries : Array[Double]
  price : Double
}

///|
impl @solvers1d.SolverFunction for QuickCap with fn value(self, volatility) {
  let mut price = 0.0
  for i in 0..<self.annuities.length() {
    price += @formulas.black_formula(
      @valuation.Call,
      self.strike,
      self.current_rates[i],
      volatility * self.expiries[i].sqrt(),
      discount=self.annuities[i],
    )
  }
  price - self.price
}

///|
impl @solvers1d.SolverFunction for QuickCap with fn derivative(_, _) {
  None
}

///|
fn QuickCap::vega(
  self : Self,
  volatility : Double,
) -> Double raise @base.QlError {
  let mut vega = 0.0
  for i in 0..<self.annuities.length() {
    let expiry = self.expiries[i]
    vega += @formulas.black_formula_vol_derivative(
      self.strike,
      self.current_rates[i],
      volatility * expiry.sqrt(),
      expiry,
      discount=self.annuities[i],
      displacement=0.0,
    )
  }
  vega
}

///|
/// Sensitivities of cap price and flat Black implied volatility to model pseudo-roots.
pub struct CapPseudoDerivative {
  priv volatility_derivatives : Array[@linear_algebra.Matrix]
  priv price_derivatives : Array[@linear_algebra.Matrix]
  priv implied_volatility : Double
}

///|
pub fn CapPseudoDerivative::new(
  input_model : &@marketmodels.MarketModel,
  strike : Double,
  start_index : Int32,
  end_index : Int32,
  first_df : Double,
) -> Self raise {
  @base.ql_require(
    start_index >= 0 && start_index < end_index,
    "for a cap pseudo derivative the start of the cap must be before the end",
  )
  @base.ql_require(
    end_index <= input_model.number_of_rates(),
    "for a cap pseudo derivative the end of the cap must before the end of the rates",
  )

  let caplets = end_index - start_index
  let rates = input_model.number_of_rates()
  let factors = input_model.number_of_factors()
  let evolution = input_model.evolution()
  let times = evolution.rate_times()
  let forwards = input_model.initial_rates()
  let curve = @curvestates.LMMCurveState::new(times)
  curve.set_on_forward_rates(forwards)
  // An empty model has no last-step covariance (D0317/D0361).
  @base.ql_require(
    input_model.number_of_steps() > 0,
    "cap pseudo derivative requires a last model step for total covariance",
  )
  let covariance = input_model.total_covariance(
    input_model.number_of_steps() - 1,
  )
  let taus = evolution.rate_taus()
  let displacements = input_model.displacements()

  let displaced_vols = []
  let annuities = []
  let initial_rates = []
  let expiries = []
  let mut cap_price = 0.0
  let mut guess = 0.0
  let mut min_vol = 1.0e10
  let mut max_vol = 0.0
  for rate in start_index..<end_index {
    let expiry = times[rate]
    let std_dev = covariance[(rate, rate)].sqrt()
    let displaced_vol = (covariance[(rate, rate)] / expiry).sqrt()
    let forward = forwards[rate]
    let annuity = curve.discount_ratio(rate + 1, 0) * taus[rate] * first_df
    let displacement = displacements[rate]
    displaced_vols.push(displaced_vol)
    annuities.push(annuity)
    initial_rates.push(forward)
    expiries.push(expiry)

    let adjusted_vol = displaced_vol * (forward + displacement) / forward
    guess += adjusted_vol
    if displaced_vol < min_vol {
      min_vol = displaced_vol
    }
    if max_vol < adjusted_vol {
      max_vol = adjusted_vol
    }
    cap_price += @formulas.black_formula(
      @valuation.Call,
      strike,
      forward,
      std_dev,
      discount=annuity,
      displacement~,
    )
  }
  guess /= caplets.to_double()

  let steps = evolution.number_of_steps()
  let first_alive = evolution.first_alive_rate()
  let price_derivatives = []
  for step in 0..<steps {
    let derivative = @linear_algebra.Matrix::new(rates, factors)
    for rate in @math.maximum(first_alive[step], start_index)..<end_index {
      let caplet = rate - start_index
      for f in 0..<factors {
        let expiry = times[rate]
        let vol_derivative = input_model.pseudo_root(step)[(rate, f)] /
          (displaced_vols[caplet] * expiry)
        let caplet_vega = @formulas.black_formula_vol_derivative(
          strike,
          forwards[rate],
          displaced_vols[caplet] * expiry.sqrt(),
          expiry,
          discount=annuities[caplet],
          displacement=displacements[rate],
        )
        derivative[(rate, f)] = vol_derivative * caplet_vega
      }
    }
    price_derivatives.push(derivative)
  }

  // QuantLib v1.44 fits an undisplaced Black volatility to the displaced cap price.
  let cap_pricer = QuickCap::{
    strike,
    annuities,
    current_rates: initial_rates,
    expiries,
    price: cap_price,
  }
  let solver = @solvers1d.Brent::new()
  solver.set_max_evaluations(1000)
  let implied_volatility = solver.solve_with_bracket(
    cap_pricer,
    1.0e-6,
    guess,
    min_vol * 0.99,
    max_vol * 1.01,
  )
  let vega = cap_pricer.vega(implied_volatility)
  let volatility_derivatives = []
  for step in 0..<steps {
    let derivative = @linear_algebra.Matrix::new(rates, factors)
    let price_derivative = price_derivatives[step]
    for rate in @math.maximum(first_alive[step], start_index)..<end_index {
      for f in 0..<factors {
        derivative[(rate, f)] = price_derivative[(rate, f)] / vega
      }
    }
    volatility_derivatives.push(derivative)
  }
  { price_derivatives, volatility_derivatives, implied_volatility, }
}

///|
pub fn CapPseudoDerivative::price_derivative(
  self : Self,
  step : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  pseudo_derivative_at(self.price_derivatives, step)
}

///|
pub fn CapPseudoDerivative::volatility_derivative(
  self : Self,
  step : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  pseudo_derivative_at(self.volatility_derivatives, step)
}

///|
pub fn CapPseudoDerivative::implied_volatility(self : Self) -> Double {
  self.implied_volatility
}
