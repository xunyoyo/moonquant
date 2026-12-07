// Ported from QuantLib v1.44 ql/processes/g2process.hpp.
// Ported from QuantLib v1.44 ql/processes/g2process.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Banca Profilo S.p.A.

///|
/// Two-factor G2++ process whose first state includes the curve fitting shift.
pub struct G2Process {
  priv base : @processes.StochasticProcessBase
  priv x0 : Double
  priv y0 : Double
  priv x_process : @core.OrnsteinUhlenbeckProcess
  priv y_process : @core.OrnsteinUhlenbeckProcess
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv a : Double
  priv sigma : Double
  priv b : Double
  priv eta : Double
  priv rho : Double
}

///|
/// Two-factor G2++ process under a T-forward measure.
pub struct G2ForwardProcess {
  priv base : ForwardMeasureProcessBase
  priv x0 : Double
  priv y0 : Double
  priv x_process : @core.OrnsteinUhlenbeckProcess
  priv y_process : @core.OrnsteinUhlenbeckProcess
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
  priv a : Double
  priv sigma : Double
  priv b : Double
  priv eta : Double
  priv rho : Double
}

///|
/// Read-only access to the term-structure handle held by a G2 process.
pub struct YieldTermStructureHandleView {
  priv handle : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn YieldTermStructureHandleView::empty(
  self : YieldTermStructureHandleView,
) -> Bool {
  self.handle.empty()
}

///|
pub fn YieldTermStructureHandleView::get(
  self : YieldTermStructureHandleView,
) -> &@yield.YieldTermStructure raise @base.QlError {
  self.handle.get()
}

///|
pub fn G2Process::new(
  a : Double,
  sigma : Double,
  b : Double,
  eta : Double,
  rho : Double,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> G2Process raise @base.QlError {
  let handle = term_structure.unwrap_or(empty_yield_handle())
  let base = @processes.StochasticProcessBase::new()
  base.node().register_with(@observe.Observable::node(handle))
  {
    base,
    x0: 0.0,
    y0: 0.0,
    x_process: @core.OrnsteinUhlenbeckProcess::new(a, sigma),
    y_process: @core.OrnsteinUhlenbeckProcess::new(b, eta),
    term_structure: handle,
    a,
    sigma,
    b,
    eta,
    rho,
  }
}

///|
pub fn G2ForwardProcess::new(
  a : Double,
  sigma : Double,
  b : Double,
  eta : Double,
  rho : Double,
  term_structure? : @observe.Handle[&@yield.YieldTermStructure],
) -> G2ForwardProcess raise @base.QlError {
  let handle = term_structure.unwrap_or(empty_yield_handle())
  let base = ForwardMeasureProcessBase::new()
  base.process_base().node().register_with(@observe.Observable::node(handle))
  {
    base,
    x0: 0.0,
    y0: 0.0,
    x_process: @core.OrnsteinUhlenbeckProcess::new(a, sigma),
    y_process: @core.OrnsteinUhlenbeckProcess::new(b, eta),
    term_structure: handle,
    a,
    sigma,
    b,
    eta,
    rho,
  }
}

///|
fn empty_yield_handle() -> @observe.Handle[&@yield.YieldTermStructure] {
  @observe.Handle::new(curve => @observe.Observable::node(curve))
}

///|
fn g2_phi(
  self_a : Double,
  self_sigma : Double,
  self_b : Double,
  self_eta : Double,
  self_rho : Double,
  curve : @observe.Handle[&@yield.YieldTermStructure],
  t : Double,
) -> Double raise @base.QlError {
  @base.ql_require(!curve.empty(), "no term structure given to G2Process")
  let f = @yield.YieldTermStructure::forward_rate_times(
    curve.get(),
    t,
    t,
    @curvebase.Continuous,
  ).rate()
  let u = self_sigma * (1.0 - @math.exp(-self_a * t)) / self_a
  let v = self_eta * (1.0 - @math.exp(-self_b * t)) / self_b
  0.5 * u * u + 0.5 * v * v + self_rho * u * v + f
}

///|
fn g2_diffusion(
  self_sigma : Double,
  self_eta : Double,
  self_rho : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let result = @linear_algebra.Matrix::new(2, 2)
  result.set((0, 0), self_sigma)
  result.set((0, 1), 0.0)
  result.set((1, 0), self_rho * self_sigma)
  result.set((1, 1), (1.0 - self_rho * self_rho).sqrt() * self_eta)
  result
}

///|
fn g2_std_deviation(
  self_a : Double,
  self_sigma : Double,
  self_b : Double,
  self_eta : Double,
  self_rho : Double,
  x_process : @core.OrnsteinUhlenbeckProcess,
  y_process : @core.OrnsteinUhlenbeckProcess,
  t0 : Double,
  state : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let s1 = @processes.StochasticProcess1D::std_deviation(
    x_process,
    t0,
    state[0],
    dt,
  )
  let s2 = @processes.StochasticProcess1D::std_deviation(
    y_process,
    t0,
    state[1],
    dt,
  )
  let ea = @math.exp(-self_a * dt)
  let eb = @math.exp(-self_b * dt)
  let h = self_rho * self_sigma * self_eta / (self_a + self_b) * (1.0 - ea * eb)
  let den = 0.5 *
    self_sigma *
    self_eta *
    ((1.0 - ea * ea) * (1.0 - eb * eb) / (self_a * self_b)).sqrt()
  let new_rho = h / den
  let result = @linear_algebra.Matrix::new(2, 2)
  result.set((0, 0), s1)
  result.set((0, 1), 0.0)
  result.set((1, 0), new_rho * s2)
  result.set((1, 1), (1.0 - new_rho * new_rho).sqrt() * s2)
  result
}

///|
fn G2Process::g2_covariance(
  self : G2Process,
  t0 : Double,
  state : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let sd = g2_std_deviation(
    self.a,
    self.sigma,
    self.b,
    self.eta,
    self.rho,
    self.x_process,
    self.y_process,
    t0,
    state,
    dt,
  )
  sd.mul_checked(@linear_algebra.transpose(sd))
}

///|
fn G2ForwardProcess::g2_forward_x_drift(
  self : G2ForwardProcess,
  t : Double,
  maturity : Double,
) -> Double {
  -(self.sigma * self.sigma / self.a) *
  (1.0 - @math.exp(-self.a * (maturity - t))) -
  self.rho *
  self.sigma *
  self.eta /
  self.b *
  (1.0 - @math.exp(-self.b * (maturity - t)))
}

///|
fn G2ForwardProcess::g2_forward_y_drift(
  self : G2ForwardProcess,
  t : Double,
  maturity : Double,
) -> Double {
  -(self.eta * self.eta / self.b) * (1.0 - @math.exp(-self.b * (maturity - t))) -
  self.rho *
  self.sigma *
  self.eta /
  self.a *
  (1.0 - @math.exp(-self.a * (maturity - t)))
}

///|
fn G2ForwardProcess::g2_mx(
  self : G2ForwardProcess,
  s : Double,
  t : Double,
  maturity : Double,
) -> Double {
  let mut m = (
      self.sigma * self.sigma / (self.a * self.a) +
      self.rho * self.sigma * self.eta / (self.a * self.b)
    ) *
    (1.0 - @math.exp(-self.a * (t - s)))
  m += -self.sigma *
    self.sigma /
    (2.0 * self.a * self.a) *
    (
      @math.exp(-self.a * (maturity - t)) -
      @math.exp(-self.a * (maturity + t - 2.0 * s))
    )
  m += -self.rho *
    self.sigma *
    self.eta /
    (self.b * (self.a + self.b)) *
    (
      @math.exp(-self.b * (maturity - t)) -
      @math.exp(-self.b * maturity - self.a * t + (self.a + self.b) * s)
    )
  m
}

///|
fn G2ForwardProcess::g2_my(
  self : G2ForwardProcess,
  s : Double,
  t : Double,
  maturity : Double,
) -> Double {
  let mut m = (
      self.eta * self.eta / (self.b * self.b) +
      self.rho * self.sigma * self.eta / (self.a * self.b)
    ) *
    (1.0 - @math.exp(-self.b * (t - s)))
  m += -self.eta *
    self.eta /
    (2.0 * self.b * self.b) *
    (
      @math.exp(-self.b * (maturity - t)) -
      @math.exp(-self.b * (maturity + t - 2.0 * s))
    )
  m += -self.rho *
    self.sigma *
    self.eta /
    (self.a * (self.a + self.b)) *
    (
      @math.exp(-self.a * (maturity - t)) -
      @math.exp(-self.a * maturity - self.b * t + (self.a + self.b) * s)
    )
  m
}

///|
pub impl @observe.Observable for G2Process with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for G2Process with fn base(self) {
  self.base
}

///|
pub impl @processes.StochasticProcess for G2Process with fn size(_) {
  2
}

///|
pub impl @processes.StochasticProcess for G2Process with fn initial_values(self) raise @base.QlError {
  let x = if self.term_structure.empty() { self.x0() } else { self.phi(0.0) }
  @linear_algebra.QlArray::from_iter([x, self.y0].iter())
}

///|
pub impl @processes.StochasticProcess for G2Process with fn drift(
  self,
  t,
  state,
) raise @base.QlError {
  let shift = if self.term_structure.empty() {
    0.0
  } else {
    let p = self.phi(t)
    self.a * p + (self.phi(t + 1.0e-4) - p) / 1.0e-4
  }
  @linear_algebra.QlArray::from_iter(
    [
      @processes.StochasticProcess1D::drift(self.x_process, t, state[0]) + shift,
      @processes.StochasticProcess1D::drift(self.y_process, t, state[1]),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for G2Process with fn diffusion(
  self,
  _t,
  _state,
) raise @base.QlError {
  g2_diffusion(self.sigma, self.eta, self.rho)
}

///|
pub impl @processes.StochasticProcess for G2Process with fn expectation(
  self,
  t0,
  state,
  dt,
) raise @base.QlError {
  let shift = if self.term_structure.empty() {
    0.0
  } else {
    self.phi(t0 + dt) - self.phi(t0) * @math.exp(-self.a * dt)
  }
  @linear_algebra.QlArray::from_iter(
    [
      @processes.StochasticProcess1D::expectation(
        self.x_process,
        t0,
        state[0],
        dt,
      ) +
      shift,
      @processes.StochasticProcess1D::expectation(
        self.y_process,
        t0,
        state[1],
        dt,
      ),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for G2Process with fn std_deviation(
  self,
  t0,
  state,
  dt,
) raise @base.QlError {
  g2_std_deviation(
    self.a,
    self.sigma,
    self.b,
    self.eta,
    self.rho,
    self.x_process,
    self.y_process,
    t0,
    state,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess for G2Process with fn covariance(
  self,
  t0,
  state,
  dt,
) raise @base.QlError {
  self.g2_covariance(t0, state, dt)
}

///|
pub fn G2Process::x0(self : G2Process) -> Double raise @base.QlError {
  if self.term_structure.empty() {
    self.x0
  } else {
    self.phi(0.0)
  }
}

///|
pub fn G2Process::y0(self : G2Process) -> Double {
  0.0
}

///|
pub fn G2Process::a(self : G2Process) -> Double {
  self.a
}

///|
pub fn G2Process::sigma(self : G2Process) -> Double {
  self.sigma
}

///|
pub fn G2Process::b(self : G2Process) -> Double {
  self.b
}

///|
pub fn G2Process::eta(self : G2Process) -> Double {
  self.eta
}

///|
pub fn G2Process::rho(self : G2Process) -> Double {
  self.rho
}

///|
pub fn G2Process::termStructure(
  self : G2Process,
) -> YieldTermStructureHandleView {
  { handle: self.term_structure, }
}

///|
pub fn G2Process::phi(
  self : G2Process,
  t : Double,
) -> Double raise @base.QlError {
  g2_phi(self.a, self.sigma, self.b, self.eta, self.rho, self.term_structure, t)
}

///|
pub fn G2Process::shortRate(
  _self : G2Process,
  _t : Double,
  x : Double,
  y : Double,
) -> Double {
  x + y
}

///|
pub impl @observe.Observable for G2ForwardProcess with fn node(self) {
  @processes.StochasticProcessBase::node(self.base.process_base())
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn base(self) {
  self.base.process_base()
}

///|
pub impl ForwardMeasureProcess for G2ForwardProcess with fn forward_measure_base(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn size(_) {
  2
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn initial_values(
  self,
) raise @base.QlError {
  let x = if self.term_structure.empty() {
    0.0
  } else {
    g2_phi(
      self.a,
      self.sigma,
      self.b,
      self.eta,
      self.rho,
      self.term_structure,
      0.0,
    )
  }
  @linear_algebra.QlArray::from_iter([x, 0.0].iter())
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn drift(
  self,
  t,
  state,
) raise @base.QlError {
  let shift = if self.term_structure.empty() {
    0.0
  } else {
    let p = g2_phi(
      self.a,
      self.sigma,
      self.b,
      self.eta,
      self.rho,
      self.term_structure,
      t,
    )
    self.a * p +
    (
      g2_phi(
        self.a,
        self.sigma,
        self.b,
        self.eta,
        self.rho,
        self.term_structure,
        t + 1.0e-4,
      ) -
      p
    ) /
    1.0e-4
  }
  @linear_algebra.QlArray::from_iter(
    [
      @processes.StochasticProcess1D::drift(self.x_process, t, state[0]) +
      self.g2_forward_x_drift(t, self.base.forward_measure_time) +
      shift,
      @processes.StochasticProcess1D::drift(self.y_process, t, state[1]) +
      self.g2_forward_y_drift(t, self.base.forward_measure_time),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn diffusion(
  self,
  _t,
  _state,
) raise @base.QlError {
  g2_diffusion(self.sigma, self.eta, self.rho)
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn expectation(
  self,
  t0,
  state,
  dt,
) raise @base.QlError {
  let shift = if self.term_structure.empty() {
    0.0
  } else {
    g2_phi(
      self.a,
      self.sigma,
      self.b,
      self.eta,
      self.rho,
      self.term_structure,
      t0 + dt,
    ) -
    g2_phi(
      self.a,
      self.sigma,
      self.b,
      self.eta,
      self.rho,
      self.term_structure,
      t0,
    ) *
    @math.exp(-self.a * dt)
  }
  @linear_algebra.QlArray::from_iter(
    [
      @processes.StochasticProcess1D::expectation(
        self.x_process,
        t0,
        state[0],
        dt,
      ) -
      self.g2_mx(t0, t0 + dt, self.base.forward_measure_time) +
      shift,
      @processes.StochasticProcess1D::expectation(
        self.y_process,
        t0,
        state[1],
        dt,
      ) -
      self.g2_my(t0, t0 + dt, self.base.forward_measure_time),
    ].iter(),
  )
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn std_deviation(
  self,
  t0,
  state,
  dt,
) raise @base.QlError {
  g2_std_deviation(
    self.a,
    self.sigma,
    self.b,
    self.eta,
    self.rho,
    self.x_process,
    self.y_process,
    t0,
    state,
    dt,
  )
}

///|
pub impl @processes.StochasticProcess for G2ForwardProcess with fn covariance(
  self,
  t0,
  state,
  dt,
) raise @base.QlError {
  let sd = g2_std_deviation(
    self.a,
    self.sigma,
    self.b,
    self.eta,
    self.rho,
    self.x_process,
    self.y_process,
    t0,
    state,
    dt,
  )
  sd.mul_checked(@linear_algebra.transpose(sd))
}

///|
pub fn G2ForwardProcess::termStructure(
  self : G2ForwardProcess,
) -> YieldTermStructureHandleView {
  { handle: self.term_structure, }
}

///|
pub fn G2ForwardProcess::phi(
  self : G2ForwardProcess,
  t : Double,
) -> Double raise @base.QlError {
  g2_phi(self.a, self.sigma, self.b, self.eta, self.rho, self.term_structure, t)
}

///|
pub fn G2ForwardProcess::shortRate(
  _self : G2ForwardProcess,
  _t : Double,
  x : Double,
  y : Double,
) -> Double {
  x + y
}
