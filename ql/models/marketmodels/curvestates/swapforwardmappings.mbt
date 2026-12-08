// Ported from QuantLib v1.44 ql/models/marketmodels/swapforwardmappings.hpp.
// Ported from QuantLib v1.44 ql/models/marketmodels/swapforwardmappings.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006, 2008 Mark Joshi

///|
/// Nominal owner of the static functions in QuantLib's SwapForwardMappings class.
pub struct SwapForwardMappings {}

///|
pub fn annuity(
  cs : &@marketmodels.CurveState,
  start_index : Int32,
  end_index : Int32,
  numeraire_index : Int32,
) -> Double raise @base.QlError {
  let mut result = 0.0
  let taus = cs.rate_taus()
  for i in start_index..<end_index {
    result += taus[i] * cs.discount_ratio(i + 1, numeraire_index)
  }
  result
}

///|
pub fn swap_derivative(
  cs : &@marketmodels.CurveState,
  start_index : Int32,
  end_index : Int32,
  forward_index : Int32,
) -> Double raise @base.QlError {
  if forward_index < start_index || forward_index >= end_index {
    return 0.0
  }
  let taus = cs.rate_taus()
  let numerator = cs.discount_ratio(start_index, end_index) - 1.0
  let swap_annuity = annuity(cs, start_index, end_index, end_index)
  let ratio = taus[forward_index] /
    (1.0 + taus[forward_index] * cs.forward_rate(forward_index))
  let part1 = ratio * (numerator + 1.0) / swap_annuity
  let mut part2 = numerator / (swap_annuity * swap_annuity)
  if forward_index >= 1 {
    part2 *= ratio * annuity(cs, start_index, forward_index, end_index)
  } else {
    part2 = 0.0
  }
  part1 - part2
}

///|
pub fn coterminal_swap_forward_jacobian(
  cs : &@marketmodels.CurveState,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  let forwards = cs.forward_rates()
  let taus = cs.rate_taus()
  let floating_values = Array::make(n, 0.0)
  for k in 0..<n {
    floating_values[k] = cs.discount_ratio(k, n) - 1.0
  }
  let jacobian = @linear_algebra.Matrix::new(n, n)
  for i in 0..<n {
    for j in i..<n {
      let bi = cs.coterminal_swap_annuity(n, i)
      let bj = cs.coterminal_swap_annuity(n, j)
      let first = taus[j] / cs.coterminal_swap_annuity(j + 1, i)
      let ratio = taus[j] / (1.0 + forwards[j] * taus[j])
      let second = ratio *
        (-floating_values[j] * bi + floating_values[i] * bj) /
        (bi * bi)
      jacobian.set((i, j), first + second)
    }
  }
  jacobian
}

///|
pub fn coterminal_swap_zed_matrix(
  cs : &@marketmodels.CurveState,
  displacement : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  let z_matrix = coterminal_swap_forward_jacobian(cs)
  let forwards = cs.forward_rates()
  let swap_rates = cs.coterminal_swap_rates()
  for i in 0..<n {
    for j in i..<n {
      z_matrix.set(
        (i, j),
        z_matrix[(i, j)] *
        (forwards[j] + displacement) /
        (swap_rates[i] + displacement),
      )
    }
  }
  z_matrix
}

///|
pub fn coinitial_swap_forward_jacobian(
  cs : &@marketmodels.CurveState,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  let jacobian = @linear_algebra.Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      jacobian.set((i, j), swap_derivative(cs, 0, i + 1, j))
    }
  }
  jacobian
}

///|
pub fn cm_swap_forward_jacobian(
  cs : &@marketmodels.CurveState,
  spanning_forwards : Int32,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  let jacobian = @linear_algebra.Matrix::new(n, n)
  for i in 0..<n {
    for j in 0..<n {
      jacobian.set(
        (i, j),
        swap_derivative(cs, i, n.min(i + spanning_forwards), j),
      )
    }
  }
  jacobian
}

///|
pub fn coinitial_swap_zed_matrix(
  cs : &@marketmodels.CurveState,
  displacement : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  let z_matrix = coinitial_swap_forward_jacobian(cs)
  let forwards = cs.forward_rates()
  let swap_rates = Array::make(n, 0.0)
  for i in 0..<n {
    swap_rates[i] = cs.cm_swap_rate(0, i + 1)
  }
  for i in 0..<n {
    for j in i..<n {
      z_matrix.set(
        (i, j),
        z_matrix[(i, j)] *
        (forwards[j] + displacement) /
        (swap_rates[i] + displacement),
      )
    }
  }
  z_matrix
}

///|
pub fn cm_swap_zed_matrix(
  cs : &@marketmodels.CurveState,
  spanning_forwards : Int32,
  displacement : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let n = cs.number_of_rates()
  let z_matrix = cm_swap_forward_jacobian(cs, spanning_forwards)
  let forwards = cs.forward_rates()
  let swap_rates = Array::make(n, 0.0)
  for i in 0..<n {
    swap_rates[i] = cs.cm_swap_rate(i, spanning_forwards)
  }
  for i in 0..<n {
    for j in i..<n {
      z_matrix.set(
        (i, j),
        z_matrix[(i, j)] *
        (forwards[j] + displacement) /
        (swap_rates[i] + displacement),
      )
    }
  }
  z_matrix
}

///|
pub fn swaption_implied_volatility(
  vol_structure : &@marketmodels.MarketModel,
  start_index : Int32,
  end_index : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(
    start_index < end_index,
    "start index must be before end index in swaptionImpliedVolatility",
  )
  let evolution = vol_structure.evolution()
  let state = LMMCurveState::new(evolution.rate_times())
  state.set_on_forward_rates(vol_structure.initial_rates())
  let displacement = vol_structure.displacements()[0]
  let cms_zed = cm_swap_zed_matrix(state, end_index - start_index, displacement)
  let first_alive_rate = evolution.first_alive_rate()
  let factors = vol_structure.number_of_factors()
  let mut variance = 0.0
  let mut index = 0
  while index < evolution.number_of_steps() &&
        start_index >= first_alive_rate[index] {
    let this_pseudo = vol_structure.pseudo_root(index)
    let mut this_variance = 0.0
    for factor in 0..<factors {
      let mut sum = 0.0
      for j in start_index..<end_index {
        sum += cms_zed[(start_index, j)] * this_pseudo[(j, factor)]
      }
      this_variance += sum * sum
    }
    variance += this_variance
    index += 1
  }
  let expiry = evolution.rate_times()[start_index]
  (variance / expiry).sqrt()
}
