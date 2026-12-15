// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmhestongreensfct.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmhestongreensfct.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Klaus Spanderen

///|
/// Method used to calculate the Heston transition density on the mesher.
pub(all) enum Algorithm {
  ZeroCorrelation
  Gaussian
  SemiAnalytical
}

///|
/// Heston Fokker-Planck Green's function.
pub struct FdmHestonGreensFct {
  priv l0_ : Double
  priv mesher_ : &@grid.FdmMesher
  priv process_ : @heston.HestonProcess
  priv trafo_type_ : TransformationType
}

///|
pub fn FdmHestonGreensFct::new(
  mesher : &@grid.FdmMesher,
  process : @heston.HestonProcess,
  trafo_type : TransformationType,
  l0~ : Double = 1.0,
) -> FdmHestonGreensFct {
  { l0_: l0, mesher_: mesher, process_: process, trafo_type_: trafo_type, }
}

///|
pub fn FdmHestonGreensFct::get(
  self : FdmHestonGreensFct,
  t : Double,
  algorithm : Algorithm,
) -> @linear_algebra.QlArray raise @base.QlError {
  let risk_free_rate = self.process_
    .risk_free_rate()
    .get()
    .forward_rate_times(0.0, t, @curvebase.Continuous)
    .rate()
  let dividend_yield = self.process_
    .dividend_yield()
    .get()
    .forward_rate_times(0.0, t, @curvebase.Continuous)
    .rate()
  let spot = self.process_.s0().get().value()
  let initial_variance = self.process_.v0()
  let x0 = @math.ln(spot) +
    (
      risk_free_rate -
      dividend_yield -
      0.5 * initial_variance * self.l0_ * self.l0_
    ) *
    t
  let rho = self.process_.rho()
  let theta = self.process_.theta()
  let kappa = self.process_.kappa()
  let sigma = self.process_.sigma()
  let layout = self.mesher_.layout()
  let density = @linear_algebra.QlArray::new(layout.size())
  let iter = layout.begin()
  let end = layout.end()
  while iter != end {
    let x = self.mesher_.location(iter, 0)
    let v = if self.trafo_type_ != Log {
      self.mesher_.location(iter, 1)
    } else {
      @math.exp(self.mesher_.location(iter, 1))
    }
    let mut value = match algorithm {
      ZeroCorrelation => {
        let sd_x = self.l0_ * (initial_variance * t).sqrt()
        let p_x = @base.M_1_SQRTPI *
          @base.M_SQRT1_2 /
          sd_x *
          @math.exp(-0.5 * ((x - x0) / sd_x) * ((x - x0) / sd_x))
        let p_v = @base.ql_wrap(fn() {
          @densities.SquareRootProcessRNDCalculator::new(
            initial_variance, kappa, theta, sigma,
          ).pdf(v, t)
        })
        p_v * p_x
      }
      SemiAnalytical => self.process_.pdf(x, v, t, eps=0.0001)
      Gaussian => {
        let sd_x = self.l0_ * (initial_variance * t).sqrt()
        let sd_v = sigma * (initial_variance * t).sqrt()
        let z0 = initial_variance + kappa * (theta - initial_variance) * t
        1.0 /
        (@base.M_TWOPI * sd_x * sd_v * (1.0 - rho * rho).sqrt()) *
        @math.exp(
          -((x - x0) / sd_x * ((x - x0) / sd_x) +
          (v - z0) / sd_v * ((v - z0) / sd_v) -
          2.0 * rho * (x - x0) * (v - z0) / (sd_x * sd_v)) /
          (2.0 * (1.0 - rho * rho)),
        )
      }
    }
    value = match self.trafo_type_ {
      Log => value * v
      Plain => value
      Power => value * @math.pow(v, 1.0 - 2.0 * kappa * theta / (sigma * sigma))
    }
    density.set(iter.index(), value)
    iter.next()
  }
  density
}
