// Ported from QuantLib v1.44 ql/experimental/processes/klugeextouprocess.hpp.
// Ported from QuantLib v1.44 ql/experimental/processes/klugeextouprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen

///|
/// Correlated Kluge and extended Ornstein-Uhlenbeck process.
pub struct KlugeExtOUProcess {
  priv base : @stochastic.StochasticProcessBase
  priv rho : Double
  priv sqrt_m_rho : Double
  priv kluge_process : ExtOUWithJumpsProcess
  priv ou_process : ExtendedOrnsteinUhlenbeckProcess
}

///|
pub fn KlugeExtOUProcess::new(
  rho : Double,
  kluge_process : ExtOUWithJumpsProcess,
  ou_process : ExtendedOrnsteinUhlenbeckProcess,
) -> KlugeExtOUProcess raise @base.QlError {
  {
    base: @stochastic.StochasticProcessBase::new(),
    rho,
    sqrt_m_rho: (1.0 - rho * rho).sqrt(),
    kluge_process,
    ou_process,
  }
}

///|
pub fn KlugeExtOUProcess::rho(self : KlugeExtOUProcess) -> Double {
  self.rho
}

///|
pub fn KlugeExtOUProcess::get_kluge_process(
  self : KlugeExtOUProcess,
) -> ExtOUWithJumpsProcess {
  self.kluge_process
}

///|
pub fn KlugeExtOUProcess::get_ext_ou_process(
  self : KlugeExtOUProcess,
) -> ExtendedOrnsteinUhlenbeckProcess {
  self.ou_process
}

///|
pub impl @observe.Observable for KlugeExtOUProcess with fn node(self) {
  self.base.node()
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn base(self) {
  self.base
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn size(self) {
  @stochastic.StochasticProcess::size(self.kluge_process) + 1
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn factors(
  self,
) {
  @stochastic.StochasticProcess::factors(self.kluge_process) + 1
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn initial_values(
  self,
) raise {
  let size = @stochastic.StochasticProcess::size(self)
  let values = @linear_algebra.QlArray::new(size)
  let kluge_values = @stochastic.StochasticProcess::initial_values(
    self.kluge_process,
  )
  for i in 0..<kluge_values.length() {
    values.set(i, kluge_values.get_checked(i))
  }
  values.set(size - 1, @stochastic.StochasticProcess1D::x0(self.ou_process))
  values
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn drift(
  self,
  time,
  x,
) raise {
  let size = @stochastic.StochasticProcess::size(self)
  let values = @linear_algebra.QlArray::new(size)
  let kluge_drift = @stochastic.StochasticProcess::drift(
    self.kluge_process,
    time,
    x,
  )
  for i in 0..<kluge_drift.length() {
    values.set(i, kluge_drift.get_checked(i))
  }
  values.set(
    size - 1,
    @stochastic.StochasticProcess1D::drift(
      self.ou_process,
      time,
      x.get_checked(size - 1),
    ),
  )
  values
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn diffusion(
  self,
  time,
  x,
) raise {
  let size = @stochastic.StochasticProcess::size(self)
  let factors = @stochastic.StochasticProcess::factors(self)
  let result = @linear_algebra.Matrix::new(size, factors)
  let _ = @stochastic.StochasticProcess1D::diffusion(
    self.ou_process,
    time,
    x.get_checked(x.length() - 1),
  )
  let kluge_diffusion = @stochastic.StochasticProcess::diffusion(
    self.kluge_process,
    time,
    x,
  )
  result.set((0, 0), kluge_diffusion.get_checked(0, 0))
  // D0317: QuantLib v1.44 writes to the out-of-bounds row size() at line 70.
  @base.ql_fail(
    "ql/experimental/processes/klugeextouprocess.cpp:70: diffusion matrix row \{size} out of bounds (\{size} rows)",
  )
}

///|
pub impl @stochastic.StochasticProcess for KlugeExtOUProcess with fn evolve(
  self,
  time,
  x,
  dt,
  dw,
) raise {
  let size = @stochastic.StochasticProcess::size(self)
  let result = @linear_algebra.QlArray::new(size)
  let kluge_evolved = @stochastic.StochasticProcess::evolve(
    self.kluge_process,
    time,
    x,
    dt,
    dw,
  )
  for i in 0..<kluge_evolved.length() {
    result.set(i, kluge_evolved.get_checked(i))
  }
  let dz = dw.get_checked(dw.length() - 1) * self.sqrt_m_rho +
    dw.get_checked(0) * self.rho
  result.set(
    size - 1,
    @stochastic.StochasticProcess1D::evolve(
      self.ou_process,
      time,
      x.get_checked(size - 1),
      dt,
      dz,
    ),
  )
  result
}
