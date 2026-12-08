// Ported from QuantLib v1.44 ql/models/marketmodels/driftcomputation/cmsmmdriftcalculator.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/driftcomputation/cmsmmdriftcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Mark Joshi

///|
pub struct CMSMMDriftCalculator {
  priv number_of_rates : Int32
  priv number_of_factors : Int32
  priv numeraire : Int32
  priv alive : Int32
  priv displacements : Array[Double]
  priv one_over_taus : Array[Double]
  priv pseudo : @linear_algebra.Matrix
  priv spanning_forwards : Int32
}

///|
pub fn CMSMMDriftCalculator::new(
  pseudo : @linear_algebra.Matrix,
  displacements : ArrayView[Double],
  taus : ArrayView[Double],
  numeraire : Int32,
  alive : Int32,
  spanning_forwards : Int32,
) -> Self raise @base.QlError {
  let number_of_rates = taus.length()
  let number_of_factors = pseudo.columns()
  @base.ql_require(number_of_rates > 0, "Dim out of range")
  @base.ql_require(
    displacements.length() == number_of_rates,
    "Displacements out of range",
  )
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
  {
    number_of_rates,
    number_of_factors,
    numeraire,
    alive,
    displacements: displacements.to_owned(),
    one_over_taus,
    pseudo: pseudo.copy(),
    spanning_forwards,
  }
}

///|
pub fn CMSMMDriftCalculator::compute(
  self : Self,
  state : @curvestates.CMSwapCurveState,
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  let taus = state.rate_taus()
  let p_j_p_n_w_k = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates + 1,
  )
  let w_k_a_j = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates,
  )
  let w_k_a_j_n = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates,
  )
  for k in 0..<self.number_of_factors {
    p_j_p_n_w_k[(k, self.number_of_rates)] = 0.0
    w_k_a_j[(k, self.number_of_rates - 1)] = 0.0
    for j = self.number_of_rates - 2; j >= self.alive - 1; j = j - 1 {
      let rate = state.cm_swap_rate(j + 1, self.spanning_forwards)
      let end_index = (j + self.spanning_forwards + 1).min(self.number_of_rates)
      let first = rate * w_k_a_j[(k, j + 1)]
      let second = state.cm_swap_annuity(
          self.number_of_rates,
          j + 1,
          self.spanning_forwards,
        ) *
        (rate + self.displacements[j + 1]) *
        self.pseudo[(j + 1, k)]
      let third = p_j_p_n_w_k[(k, end_index)]
      p_j_p_n_w_k[(k, j + 1)] = first + second + third
      if j >= self.alive {
        w_k_a_j[(k, j)] = w_k_a_j[(k, j + 1)] +
          p_j_p_n_w_k[(k, j + 1)] * taus[j]
        if j + self.spanning_forwards + 1 <= self.number_of_rates {
          w_k_a_j[(k, j)] -= p_j_p_n_w_k[(k, end_index)] * taus[end_index - 1]
        }
      }
    }
  }
  let p_n_over_p_N = state.discount_ratio(self.number_of_rates, self.numeraire)
  for j in self.alive..<self.number_of_rates {
    for k in 0..<self.number_of_factors {
      w_k_a_j_n[(k, j)] = w_k_a_j[(k, j)] * p_n_over_p_N -
        p_j_p_n_w_k[(k, self.numeraire)] *
        p_n_over_p_N *
        state.cm_swap_annuity(self.numeraire, j, self.spanning_forwards)
    }
  }
  for j in self.alive..<self.number_of_rates {
    drifts[j] = 0.0
    for k in 0..<self.number_of_factors {
      drifts[j] += self.pseudo[(j, k)] * w_k_a_j_n[(k, j)]
    }
    drifts[j] /= -state.cm_swap_annuity(
      self.numeraire,
      j,
      self.spanning_forwards,
    )
  }
}
