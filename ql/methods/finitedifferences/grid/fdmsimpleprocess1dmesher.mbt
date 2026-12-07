// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmsimpleprocess1dmesher.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/meshers/fdmsimpleprocess1dmesher.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009, 2011 Klaus Spanderen

///|
/// One-dimensional grid obtained by averaging process quantiles over time.
pub struct FdmSimpleProcess1dMesher {
  base_ : Fdm1dMesherBase
}

///|
pub fn FdmSimpleProcess1dMesher::new(
  size : Int32,
  process : &@processes.StochasticProcess1D,
  maturity : Double,
  t_avg_steps~ : Int32 = 10,
  epsilon~ : Double = 0.0001,
  mandatory_point~ : Double = @base.null(),
) -> FdmSimpleProcess1dMesher raise @base.QlError {
  @base.ql_require(size > 1, "grid size must be greater than one")
  @base.ql_require(
    t_avg_steps > 0,
    "number of averaging steps must be positive",
  )
  let base = Fdm1dMesherBase::new(size)
  let steps = t_avg_steps.to_double()
  for step in 0..<t_avg_steps {
    let t = maturity * (step + 1).to_double() / steps
    let point = if @base.is_null(mandatory_point) {
      process.x0()
    } else {
      mandatory_point
    }
    let start_min = process.x0()
    let low = process.evolve(
      0.0,
      process.x0(),
      t,
      @distributions.InverseCumulativeNormal::standard_value(epsilon),
    )
    let q_min = min_real(min_real(point, start_min), low)
    let start_max = process.x0()
    let high = process.evolve(
      0.0,
      process.x0(),
      t,
      @distributions.InverseCumulativeNormal::standard_value(1.0 - epsilon),
    )
    let q_max = max_real(max_real(point, start_max), high)
    let dp = (1.0 - 2.0 * epsilon) / (size - 1).to_double()
    let mut p = epsilon
    base.set_location(0, base.location(0) + q_min)
    for i in 1..<(size - 1) {
      p += dp
      base.set_location(
        i,
        base.location(i) +
        process.evolve(
          0.0,
          process.x0(),
          t,
          @distributions.InverseCumulativeNormal::standard_value(p),
        ),
      )
    }
    base.set_location(size - 1, base.location(size - 1) + q_max)
  }
  for i in 0..<size {
    base.set_location(i, base.location(i) / steps)
  }
  for i in 0..<(size - 1) {
    let spacing = base.location(i + 1) - base.location(i)
    base.set_dminus(i + 1, spacing)
    base.set_dplus(i, spacing)
  }
  base.set_dplus(size - 1, @base.null())
  base.set_dminus(0, @base.null())
  { base_: base, }
}

///|
fn min_real(left : Double, right : Double) -> Double {
  if left < right {
    left
  } else {
    right
  }
}

///|
fn max_real(left : Double, right : Double) -> Double {
  if left > right {
    left
  } else {
    right
  }
}

///|
pub impl Fdm1dMesher for FdmSimpleProcess1dMesher with fn base(self) {
  self.base_
}
