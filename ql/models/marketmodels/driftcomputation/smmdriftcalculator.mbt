// Ported from QuantLib v1.44 ql/models/marketmodels/driftcomputation/smmdriftcalculator.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/driftcomputation/smmdriftcalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 Mark Joshi

///|
pub struct SMMDriftCalculator {
  priv number_of_rates : Int32
  priv number_of_factors : Int32
  priv numeraire : Int32
  priv alive : Int32
  priv displacements : Array[Double]
  priv pseudo : @linear_algebra.Matrix
}

///|
pub fn SMMDriftCalculator::new(
  pseudo : @linear_algebra.Matrix,
  displacements : ArrayView[Double],
  taus : ArrayView[Double],
  numeraire : Int32,
  alive : Int32,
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
  {
    number_of_rates,
    number_of_factors,
    numeraire,
    alive,
    displacements: displacements.to_owned(),
    pseudo: pseudo.copy(),
  }
}

///|
pub fn SMMDriftCalculator::compute(
  self : Self,
  state : @curvestates.CoterminalSwapCurveState,
  drifts : Array[Double],
) -> Unit raise @base.QlError {
  let rates = state.coterminal_swap_rates_checked()
  let taus = state.rate_taus()
  let annuities = Array::make(self.number_of_rates, 0.0)
  for j in 0..<self.number_of_rates {
    annuities[j] = state.coterminal_swap_annuity(self.number_of_rates, j)
  }
  let w_k_a_j = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates,
  )
  let w_k_p_j = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates + 1,
  )
  let w_k_a_j_shifted = @linear_algebra.Matrix::new(
    self.number_of_factors,
    self.number_of_rates,
  )
  for k in 0..<self.number_of_factors {
    for j = self.number_of_rates - 2; j >= self.alive - 1; j = j - 1 {
      let annuity = annuities[j + 1]
      w_k_p_j[(k, j + 1)] = rates[j + 1] *
        (self.pseudo[(j + 1, k)] * annuity + w_k_a_j[(k, j + 1)]) +
        self.pseudo[(j + 1, k)] * self.displacements[j + 1] * annuity
      if j >= self.alive {
        w_k_a_j[(k, j)] = w_k_p_j[(k, j + 1)] * taus[j] + w_k_a_j[(k, j + 1)]
      }
    }
  }
  let numeraire_ratio = state.discount_ratio(
    self.number_of_rates,
    self.numeraire,
  )
  for k in 0..<self.number_of_factors {
    for j in self.alive..<self.number_of_rates {
      w_k_a_j_shifted[(k, j)] = -w_k_a_j[(k, j)] / annuities[j] +
        w_k_p_j[(k, self.numeraire)] * numeraire_ratio
    }
  }
  for j in self.alive..<self.number_of_rates {
    drifts[j] = 0.0
    for k in 0..<self.number_of_factors {
      drifts[j] += w_k_a_j_shifted[(k, j)] * self.pseudo[(j, k)]
    }
  }
}
