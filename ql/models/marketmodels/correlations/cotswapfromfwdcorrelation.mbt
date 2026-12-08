// Ported from QuantLib v1.44 ql/models/marketmodels/correlations/cotswapfromfwdcorrelation.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/correlations/cotswapfromfwdcorrelation.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2007 Katiuscia Manzoni

///|
pub struct CotSwapFromFwdCorrelation {
  priv fwd_corr_ : &@marketmodels.PiecewiseConstantCorrelation
  priv number_of_rates_ : Int32
  priv swap_corr_matrices_ : Array[@linear_algebra.Matrix]
}

///|
pub fn CotSwapFromFwdCorrelation::new(
  fwd_corr : &@marketmodels.PiecewiseConstantCorrelation,
  curve_state : &@marketmodels.CurveState,
  displacement : Double,
) -> Self raise @base.QlError {
  let number_of_rates = @marketmodels.PiecewiseConstantCorrelation::number_of_rates(
    fwd_corr,
  )
  @base.ql_require(
    number_of_rates == @marketmodels.CurveState::number_of_rates(curve_state),
    "mismatch between number of rates in fwdCorr ({number_of_rates}) and curveState ({@marketmodels.CurveState::number_of_rates(curve_state)})",
  )

  let zed = @curvestates.coterminal_swap_zed_matrix(curve_state, displacement)
  let zed_t = @linear_algebra.transpose(zed)
  let fwd_corr_matrices = @marketmodels.PiecewiseConstantCorrelation::correlations(
    fwd_corr,
  )
  let swap_corr_matrices = Array::make(
    fwd_corr_matrices.length(),
    @linear_algebra.Matrix::new(number_of_rates, number_of_rates),
  )
  let rate_times = @marketmodels.CurveState::rate_times(curve_state)
  let corr_times = @marketmodels.PiecewiseConstantCorrelation::times(fwd_corr)

  for k in 0..<fwd_corr_matrices.length() {
    let covariance = zed * fwd_corr_matrices[k] * zed_t
    swap_corr_matrices[k] = @optimization.CovarianceDecomposition::new(
      covariance,
    ).correlationMatrix()

    // Match QuantLib by zeroing expired rates' correlations for j <= i.
    for i in 0..<number_of_rates {
      for j in 0..<=i {
        if corr_times[k] > rate_times[j] {
          swap_corr_matrices[k].set((i, j), 0.0)
          swap_corr_matrices[k].set((j, i), 0.0)
        }
      }
    }
  }

  {
    fwd_corr_: fwd_corr,
    number_of_rates_: number_of_rates,
    swap_corr_matrices_: swap_corr_matrices,
  }
}

///|
pub fn CotSwapFromFwdCorrelation::times(self : Self) -> Array[Double] {
  // C++ returns a const reference. Return a copy to keep internal state read-only (K0033).
  @marketmodels.PiecewiseConstantCorrelation::times(self.fwd_corr_).copy()
}

///|
pub fn CotSwapFromFwdCorrelation::rate_times(self : Self) -> Array[Double] {
  // C++ returns a const reference. Return a copy to keep internal state read-only (K0033).
  @marketmodels.PiecewiseConstantCorrelation::rate_times(self.fwd_corr_).copy()
}

///|
pub fn CotSwapFromFwdCorrelation::number_of_rates(self : Self) -> Int32 {
  self.number_of_rates_
}

///|
pub fn CotSwapFromFwdCorrelation::correlations(
  self : Self,
) -> Array[@linear_algebra.Matrix] {
  // C++ returns a const reference. Return copies to keep internal matrices read-only (K0033).
  self.swap_corr_matrices_.map(fn(matrix) { matrix.copy() })
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for CotSwapFromFwdCorrelation with fn times(
  self,
) {
  self.times()
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for CotSwapFromFwdCorrelation with fn rate_times(
  self,
) {
  self.rate_times()
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for CotSwapFromFwdCorrelation with fn correlations(
  self,
) {
  self.correlations()
}

///|
pub impl @marketmodels.PiecewiseConstantCorrelation for CotSwapFromFwdCorrelation with fn number_of_rates(
  self,
) {
  self.number_of_rates()
}
