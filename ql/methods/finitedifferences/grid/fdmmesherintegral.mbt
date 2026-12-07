// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmmesherintegral.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmmesherintegral.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Klaus Spanderen

///|
/// Recursively integrates a grid array along a composite mesher's dimensions.
pub struct FdmMesherIntegral {
  priv meshers_ : Array[&Fdm1dMesher]
  priv integrator_ : (@linear_algebra.QlArray, @linear_algebra.QlArray) -> Double raise
}

///|
pub fn FdmMesherIntegral::new(
  mesher : FdmMesherComposite,
  integrator : (@linear_algebra.QlArray, @linear_algebra.QlArray) -> Double raise,
) -> FdmMesherIntegral {
  { meshers_: mesher.get_fdm1d_meshers(), integrator_: integrator, }
}

///|
pub fn FdmMesherIntegral::integrate(
  self : FdmMesherIntegral,
  values : @linear_algebra.QlArray,
) -> Double raise {
  let last_mesher = self.meshers_[self.meshers_.length() - 1]
  let locations = last_mesher.locations()
  if self.meshers_.length() == 1 {
    return (self.integrator_)(
      @linear_algebra.QlArray::from_iter(locations.iter()),
      values,
    )
  }

  let sub_meshers = self.meshers_[:self.meshers_.length() - 1].to_owned()
  let sub_mesher = FdmMesherComposite::new(sub_meshers)
  let sub_integral = FdmMesherIntegral::new(sub_mesher, self.integrator_)
  let sub_size = sub_mesher.layout().size()
  let x = @linear_algebra.QlArray::from_iter(locations.iter())
  let g = @linear_algebra.QlArray::new(locations.length())
  let f_sub = @linear_algebra.QlArray::new(sub_size)
  for i in 0..<locations.length() {
    for j in 0..<sub_size {
      f_sub[j] = values[i * sub_size + j]
    }
    g[i] = sub_integral.integrate(f_sub)
  }
  (self.integrator_)(x, g)
}
