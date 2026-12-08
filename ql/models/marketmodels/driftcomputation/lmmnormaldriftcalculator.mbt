// Ported from QuantLib v1.44 ql/models/marketmodels/driftcomputation/lmmnormaldriftcalculator.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/driftcomputation/lmmnormaldriftcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Giorgio Facchinetti
// Copyright (C) 2007 Chiara Fornarola

///|
pub struct LMMNormalDriftCalculator {
  priv number_of_rates : Int32
  priv number_of_factors : Int32
  priv is_full_factor : Bool
  priv numeraire : Int32
  priv alive : Int32
  priv one_over_taus : Array[Double]
  priv covariance : @linear_algebra.Matrix
  priv pseudo : @linear_algebra.Matrix
  priv downs : Array[Int32]
  priv ups : Array[Int32]
}

///|
pub fn LMMNormalDriftCalculator::new(
  pseudo : @linear_algebra.Matrix,
  taus : ArrayView[Double],
  numeraire : Int32,
  alive : Int32,
) -> Self raise @base.QlError {
  let number_of_rates = taus.length()
  let number_of_factors = pseudo.columns()
  @base.ql_require(number_of_rates > 0, "Dim out of range")
  @base.ql_require(
    pseudo.rows() == number_of_rates,
    "pseudo.rows() not consistent with dim",
  )
  @base.ql_require(
    number_of_factors > 0 && number_of_factors <= number_of_rates,
    "pseudo.rows() not consistent with pseudo.columns()",
  )
  @base.ql_require(alive < number_of_rates, "Alive out of bounds")
  @base.ql_require(numeraire <= number_of_rates, "Numeraire larger than dim")
  @base.ql_require(numeraire >= alive, "Numeraire smaller than alive")
  let one_over_taus = Array::make(number_of_rates, 0.0)
  for i in 0..<number_of_rates {
    one_over_taus[i] = 1.0 / taus[i]
  }
  let covariance = pseudo.mul_checked(@linear_algebra.transpose(pseudo))
  let downs = Array::make(number_of_rates, 0)
  let ups = Array::make(number_of_rates, 0)
  for i in alive..<number_of_rates {
    downs[i] = (i + 1).min(numeraire)
    ups[i] = (i + 1).max(numeraire)
  }
  {
    number_of_rates,
    number_of_factors,
    is_full_factor: number_of_factors == number_of_rates,
    numeraire,
    alive,
    one_over_taus,
    covariance,
    pseudo: pseudo.copy(),
    downs,
    ups,
  }
}

///|
pub fn LMMNormalDriftCalculator::compute(
  self : Self,
  state : @curvestates.LMMCurveState,
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  self.compute_forwards(state.forward_rates_checked(), drifts)
}

///|
pub fn LMMNormalDriftCalculator::compute_forwards(
  self : Self,
  forwards : ArrayView[Double],
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  if self.is_full_factor {
    self.compute_plain_forwards(forwards, drifts)
  } else {
    self.compute_reduced_forwards(forwards, drifts)
  }
}

///|
pub fn LMMNormalDriftCalculator::compute_plain(
  self : Self,
  state : @curvestates.LMMCurveState,
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  self.compute_plain_forwards(state.forward_rates_checked(), drifts)
}

///|
pub fn LMMNormalDriftCalculator::compute_plain_forwards(
  self : Self,
  forwards : ArrayView[Double],
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  let factors = Array::make(self.number_of_rates, 0.0)
  for i in self.alive..<self.number_of_rates {
    factors[i] = 1.0 / (self.one_over_taus[i] + forwards[i])
  }
  for i in self.alive..<self.number_of_rates {
    let mut drift = 0.0
    for j in self.downs[i]..<self.ups[i] {
      drift += factors[j] * self.covariance[(i, j)]
    }
    drifts[i] = if self.numeraire > i + 1 { -drift } else { drift }
  }
}

///|
pub fn LMMNormalDriftCalculator::compute_reduced(
  self : Self,
  state : @curvestates.LMMCurveState,
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  self.compute_reduced_forwards(state.forward_rates_checked(), drifts)
}

///|
pub fn LMMNormalDriftCalculator::compute_reduced_forwards(
  self : Self,
  forwards : ArrayView[Double],
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  let factors = Array::make(self.number_of_rates, 0.0)
  for i in self.alive..<self.number_of_rates {
    factors[i] = 1.0 / (self.one_over_taus[i] + forwards[i])
  }
  let e = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates,
  )
  let anchor = (self.numeraire - 1).max(0)
  for r in 0..<self.number_of_factors {
    e[(r, anchor)] = 0.0
  }
  if self.numeraire > 0 {
    drifts[self.numeraire - 1] = 0.0
  }
  for i = self.numeraire - 2; i >= self.alive; i = i - 1 {
    drifts[i] = 0.0
    for r in 0..<self.number_of_factors {
      e[(r, i)] = e[(r, i + 1)] + factors[i + 1] * self.pseudo[(i + 1, r)]
      drifts[i] -= e[(r, i)] * self.pseudo[(i, r)]
    }
  }
  for i in self.numeraire..<self.number_of_rates {
    drifts[i] = 0.0
    for r in 0..<self.number_of_factors {
      e[(r, i)] = if i == 0 {
        factors[i] * self.pseudo[(i, r)]
      } else {
        e[(r, i - 1)] + factors[i] * self.pseudo[(i, r)]
      }
      drifts[i] += e[(r, i)] * self.pseudo[(i, r)]
    }
  }
}
