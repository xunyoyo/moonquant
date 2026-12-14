// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmcev1dmesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmcev1dmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2018 Klaus Spanderen

///|
/// Builds a one-dimensional finite-difference grid for the CEV model.
pub struct FdmCEV1dMesher {
  priv base_ : @grid.Fdm1dMesherBase
}

///|
/// Sets the grid bounds from the CEV distribution at maturity. An in-range
/// `c_point` supplies a location and relative density for a concentrating grid.
pub fn FdmCEV1dMesher::new(
  size : Int32,
  f0 : Double,
  alpha : Double,
  beta : Double,
  maturity : Double,
  eps~ : Double = 0.0001,
  scale_factor~ : Double = 1.5,
  c_point~ : (Double, Double) = (@base.null(), @base.null()),
) -> Self raise {
  // D0361: a zero-sized grid would access an empty helper's endpoints in C++.
  @base.ql_require(size > 0, "FdmCEV1dMesher requires a positive grid size")
  let calculator = CEVRNDCalculator::new(f0, alpha, beta)
  let upper_bound = scale_factor * calculator.invcdf(1.0 - eps, maturity)
  let mass_at_zero = calculator.massAtZero(maturity)
  let lower_bound = if mass_at_zero > eps {
    if beta < 0.0 {
      @base.QL_EPSILON
    } else {
      0.0
    }
  } else {
    calculator.invcdf(eps, maturity) / scale_factor
  }

  let helper : &@grid.Fdm1dMesher = if !@base.is_null(c_point.0) &&
    c_point.0 >= lower_bound &&
    c_point.0 <= upper_bound {
    @grid.Concentrating1dMesher::new(
      lower_bound,
      upper_bound,
      size,
      c_point=c_point.0,
      density=c_point.1,
    )
    as &@grid.Fdm1dMesher
  } else {
    @grid.Uniform1dMesher::new(lower_bound, upper_bound, size)
    as &@grid.Fdm1dMesher
  }

  let base = @grid.Fdm1dMesherBase::new(size)
  for i in 0..<size {
    base.set_location(i, helper.location(i))
    base.set_dplus(i, helper.dplus(i))
    base.set_dminus(i, helper.dminus(i))
  }
  { base_: base, }
}

///|
pub impl @grid.Fdm1dMesher for FdmCEV1dMesher with fn base(self) {
  self.base_
}

///|
pub extend FdmCEV1dMesher with @grid.Fdm1dMesher::{
  size,
  dplus,
  dminus,
  location,
  locations,
}
