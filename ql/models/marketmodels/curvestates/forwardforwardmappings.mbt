// Ported from QuantLib v1.44 ql/models/marketmodels/forwardforwardmappings.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/forwardforwardmappings.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Mark Joshi

///|
pub fn forward_forward_jacobian(
  cs : &@marketmodels.CurveState,
  multiplier : Int32,
  offset : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  @base.ql_require(
    offset < multiplier,
    "offset  must be less than period in forward forward mappings",
  )
  let k = (n - offset) / multiplier
  let taus = cs.rate_taus()
  let rate_times = cs.rate_times()
  let jacobian = @linear_algebra.Matrix::new(k, n)
  let mut m = offset
  for l in 0..<k {
    let df = cs.discount_ratio(m, m + multiplier)
    let big_tau = rate_times[m + multiplier] - rate_times[m]
    for _ in 0..<multiplier {
      let value = (df * taus[m] * cs.discount_ratio(m + 1, m) - 1.0) / big_tau
      jacobian.set((l, m), -value)
      m += 1
    }
  }
  jacobian
}

///|
pub fn y_matrix(
  cs : &@marketmodels.CurveState,
  short_displacements : ArrayView[Double],
  long_displacements : ArrayView[Double],
  multiplier : Int32,
  offset : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  @base.ql_require(
    offset < multiplier,
    "offset  must be less than period in forward forward mappings",
  )
  let k = (n - offset) / multiplier
  @base.ql_require(
    short_displacements.length() == n,
    "shortDisplacements must be of size equal to number of rates",
  )
  @base.ql_require(
    long_displacements.length() == k,
    "longDisplacements must be of size equal to (number of rates minus offset) divided by multiplier",
  )
  let jacobian = forward_forward_jacobian(cs, multiplier, offset)
  let rate_times = cs.rate_times()
  for i in 0..<k {
    let tau = rate_times[(i + 1) * multiplier + offset] -
      rate_times[i * multiplier + offset]
    let long_forward = (
        cs.discount_ratio(
          (i + 1) * multiplier + offset,
          i * multiplier + offset,
        ) -
        1.0
      ) /
      tau
    let long_forward_displaced = long_forward + long_displacements[i]
    for j in 0..<n {
      let short_forward_displaced = cs.forward_rate(j) + short_displacements[j]
      jacobian.set(
        (i, j),
        jacobian[(i, j)] * short_forward_displaced / long_forward_displaced,
      )
    }
  }
  jacobian
}

///|
pub fn restrict_curve_state(
  cs : &@marketmodels.CurveState,
  multiplier : Int32,
  offset : Int32,
) -> LMMCurveState raise @base.QlError {
  let n = cs.number_of_rates()
  @base.ql_require(
    offset < multiplier,
    "offset  must be less than period in forward forward mappings",
  )
  let k = (n - offset) / multiplier
  let times = Array::make(k + 1, 0.0)
  let discount_ratios = Array::make(k + 1, 0.0)
  for i in 0..<=k {
    let index = i * multiplier + offset
    times[i] = cs.rate_times()[index]
    discount_ratios[i] = cs.discount_ratio(index, 0)
  }
  let state = LMMCurveState::new(times)
  state.set_on_discount_ratios(discount_ratios)
  state
}
