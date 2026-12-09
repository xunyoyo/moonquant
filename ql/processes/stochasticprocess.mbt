// Ported from QuantLib v1.44 ql/stochasticprocess.hpp.
// Ported from QuantLib v1.44 ql/stochasticprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2005 StatPro Italia srl

///|
/// Discretization for a multidimensional stochastic process.
pub(open) trait StochasticProcessDiscretization {
  fn drift(Self, &StochasticProcess, Double, @linear_algebra.QlArray, Double) -> @linear_algebra.QlArray raise @base.QlError
  fn diffusion(
    Self,
    &StochasticProcess,
    Double,
    @linear_algebra.QlArray,
    Double,
  ) -> @linear_algebra.Matrix raise @base.QlError
  fn covariance(
    Self,
    &StochasticProcess,
    Double,
    @linear_algebra.QlArray,
    Double,
  ) -> @linear_algebra.Matrix raise @base.QlError
}

///|
/// Shared process state. Its helper accessors correspond to protected C++ members.
pub struct StochasticProcessBase {
  mut node : @observe.Node
  mut discretization : &StochasticProcessDiscretization?
}

///|
pub fn StochasticProcessBase::new(
  discretization~ : &StochasticProcessDiscretization? = None,
) -> StochasticProcessBase {
  { node: @observe.Node::new(), discretization, }
}

///|
/// Protected C++ discretization state exposed for implementations in other packages.
pub fn StochasticProcessBase::set_discretization(
  self : StochasticProcessBase,
  discretization : &StochasticProcessDiscretization?,
) -> Unit {
  self.discretization = discretization
}

///|
/// Protected C++ observer state exposed for implementations in other packages.
pub fn StochasticProcessBase::node(
  self : StochasticProcessBase,
) -> @observe.Node {
  self.node
}

///|
/// Multi-dimensional stochastic process interface.
pub(open) trait StochasticProcess: @observe.Observable {
  fn base(Self) -> StochasticProcessBase
  fn node(Self) -> @observe.Node = _
  // Maps PathGenerator's dynamic_pointer_cast<StochasticProcess1D> in
  // QuantLib ql/methods/montecarlo/pathgenerator.hpp:80-89, 96-103.
  // See K0053 and approved decision D0185.
  fn as_stochastic_process_1d(Self) -> &StochasticProcess1D? = _
  fn size(Self) -> Int32
  fn initial_values(Self) -> @linear_algebra.QlArray raise @base.QlError
  fn drift(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError
  fn diffusion(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError
  fn factors(Self) -> Int32 = _
  fn expectation(Self, Double, @linear_algebra.QlArray, Double) -> @linear_algebra.QlArray raise @base.QlError = _
  fn std_deviation(Self, Double, @linear_algebra.QlArray, Double) -> @linear_algebra.Matrix raise @base.QlError = _
  fn covariance(Self, Double, @linear_algebra.QlArray, Double) -> @linear_algebra.Matrix raise @base.QlError = _
  fn evolve(
    Self,
    Double,
    @linear_algebra.QlArray,
    Double,
    @linear_algebra.QlArray,
  ) -> @linear_algebra.QlArray raise @base.QlError = _
  fn apply(Self, @linear_algebra.QlArray, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
  fn time(Self, @time.Date) -> Double raise @base.QlError = _
  fn update(Self) -> Unit = _
}

///|
impl StochasticProcess with fn node(self) {
  @observe.Observable::node(self)
}

///|
impl StochasticProcess with fn as_stochastic_process_1d(_self) {
  None
}

///|
impl StochasticProcess with fn factors(self) {
  self.size()
}

///|
impl StochasticProcess with fn expectation(self, t0, x0, dt) raise {
  let discretization = match self.base().discretization {
    Some(discretization) => discretization
    None => @base.ql_fail("stochastic process discretization is not set")
  }
  self.apply(x0, discretization.drift(self, t0, x0, dt))
}

///|
impl StochasticProcess with fn std_deviation(self, t0, x0, dt) raise {
  let discretization = match self.base().discretization {
    Some(discretization) => discretization
    None => @base.ql_fail("stochastic process discretization is not set")
  }
  discretization.diffusion(self, t0, x0, dt)
}

///|
impl StochasticProcess with fn covariance(self, t0, x0, dt) raise {
  let discretization = match self.base().discretization {
    Some(discretization) => discretization
    None => @base.ql_fail("stochastic process discretization is not set")
  }
  discretization.covariance(self, t0, x0, dt)
}

///|
impl StochasticProcess with fn evolve(self, t0, x0, dt, dw) raise {
  self.apply(
    self.expectation(t0, x0, dt),
    self.std_deviation(t0, x0, dt).mul_vector(dw),
  )
}

///|
impl StochasticProcess with fn apply(_self, x0, dx) raise {
  x0.add_checked(dx)
}

///|
impl StochasticProcess with fn time(_self, _date) raise {
  @base.ql_fail("date/time conversion not supported")
}

///|
impl StochasticProcess with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|
/// Discretization for a one-dimensional stochastic process.
pub(open) trait StochasticProcess1DDiscretization {
  fn drift(Self, &StochasticProcess1D, Double, Double, Double) -> Double raise @base.QlError
  fn diffusion(Self, &StochasticProcess1D, Double, Double, Double) -> Double raise @base.QlError
  fn variance(Self, &StochasticProcess1D, Double, Double, Double) -> Double raise @base.QlError
}

///|
/// One-dimensional process state. The embedded general state supplies observer support.
pub struct StochasticProcess1DBase {
  process : StochasticProcessBase
  mut discretization : &StochasticProcess1DDiscretization?
}

///|
/// Returns the general process state shared with the C++ parent class.
pub fn StochasticProcess1DBase::process_base(
  self : StochasticProcess1DBase,
) -> StochasticProcessBase {
  self.process
}

///|
pub fn StochasticProcess1DBase::new(
  discretization~ : &StochasticProcess1DDiscretization? = None,
) -> StochasticProcess1DBase {
  { process: StochasticProcessBase::new(), discretization, }
}

///|
/// Protected C++ discretization state exposed for implementations in other packages.
pub fn StochasticProcess1DBase::set_discretization(
  self : StochasticProcess1DBase,
  discretization : &StochasticProcess1DDiscretization?,
) -> Unit {
  self.discretization = discretization
}

///|
/// Protected C++ observer state exposed for implementations in other packages.
pub fn StochasticProcess1DBase::node(
  self : StochasticProcess1DBase,
) -> @observe.Node {
  self.process.node()
}

///|
pub(open) trait StochasticProcess1D: @observe.Observable {
  fn node(Self) -> @observe.Node = _
  fn publish_self(Self) -> Unit = _
  fn time(Self, @time.Date) -> Double raise @base.QlError = _
  fn update(Self) -> Unit = _
  fn base_1d(Self) -> StochasticProcess1DBase
  fn factors(Self) -> Int32 = _
  fn x0(Self) -> Double raise @base.QlError
  fn drift(Self, Double, Double) -> Double raise @base.QlError
  fn diffusion(Self, Double, Double) -> Double raise @base.QlError
  fn expectation(Self, Double, Double, Double) -> Double raise @base.QlError = _
  fn std_deviation(Self, Double, Double, Double) -> Double raise @base.QlError = _
  fn variance(Self, Double, Double, Double) -> Double raise @base.QlError = _
  fn evolve(Self, Double, Double, Double, Double) -> Double raise @base.QlError = _
  // D0267 aligns the one-dimensional signature with other raising process methods.
  fn apply(Self, Double, Double) -> Double raise @base.QlError = _
}

///|
// Allows downstream process types to implement the cast protocol (D0236, K0056).
impl StochasticProcess1D with fn publish_self(_) {
  ()
}

///|
impl StochasticProcess1D with fn node(self) {
  @observe.Observable::node(self)
}

///|
impl StochasticProcess1D with fn time(_self, _date) raise {
  @base.ql_fail("date/time conversion not supported")
}

///|
impl StochasticProcess1D with fn update(self) {
  @observe.Observable::node(self).touch()
}

///|
impl StochasticProcess1D with fn factors(_self) {
  1
}

///|
impl StochasticProcess1D with fn expectation(self, t0, x0, dt) raise {
  let disc = match self.base_1d().discretization {
    Some(disc) => disc
    None => @base.ql_fail("stochastic process discretization is not set")
  }
  self.apply(x0, disc.drift(self, t0, x0, dt))
}

///|
impl StochasticProcess1D with fn std_deviation(self, t0, x0, dt) raise {
  let disc = match self.base_1d().discretization {
    Some(disc) => disc
    None => @base.ql_fail("stochastic process discretization is not set")
  }
  disc.diffusion(self, t0, x0, dt)
}

///|
impl StochasticProcess1D with fn variance(self, t0, x0, dt) raise {
  let disc = match self.base_1d().discretization {
    Some(disc) => disc
    None => @base.ql_fail("stochastic process discretization is not set")
  }
  disc.variance(self, t0, x0, dt)
}

///|
impl StochasticProcess1D with fn evolve(self, t0, x0, dt, dw) raise {
  self.apply(self.expectation(t0, x0, dt), self.std_deviation(t0, x0, dt) * dw)
}

///|
impl StochasticProcess1D with fn apply(_self, x0, dx) raise {
  x0 + dx
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn factors(self) {
  self.process.factors()
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn as_stochastic_process_1d(
  self,
) {
  Some(self.process)
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn time(self, date) raise {
  self.process.time(date)
}

///|
/// C++ exposes a one-dimensional process as a StochasticProcess base object.
/// MoonBit traits cannot inherit and override the array methods in one trait
/// implementation, so this view provides the same parent interface explicitly.
pub struct StochasticProcess1DView {
  process : &StochasticProcess1D
}

///|
pub fn &StochasticProcess1D::stochastic_process_1d_as_process(
  self : &StochasticProcess1D,
) -> StochasticProcess1DView {
  { process: self, }
}

///|
impl @observe.Observable for StochasticProcess1DView with fn node(self) {
  self.process.node()
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn base(self) {
  self.process.base_1d().process_base()
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn size(_self) {
  1
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn initial_values(
  self,
) raise {
  @linear_algebra.QlArray::from_iter([self.process.x0()].iter())
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn drift(self, t, x) raise {
  @base.ql_require(x.length() == 1, "1-D array required")
  @linear_algebra.QlArray::from_iter([self.process.drift(t, x[0])].iter())
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn diffusion(
  self,
  t,
  x,
) raise {
  @base.ql_require(x.length() == 1, "1-D array required")
  @linear_algebra.Matrix::new(1, 1, fill=self.process.diffusion(t, x[0]))
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn expectation(
  self,
  t0,
  x0,
  dt,
) raise {
  @base.ql_require(x0.length() == 1, "1-D array required")
  @linear_algebra.QlArray::from_iter(
    [self.process.expectation(t0, x0[0], dt)].iter(),
  )
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn std_deviation(
  self,
  t0,
  x0,
  dt,
) raise {
  @base.ql_require(x0.length() == 1, "1-D array required")
  @linear_algebra.Matrix::new(
    1,
    1,
    fill=self.process.std_deviation(t0, x0[0], dt),
  )
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn covariance(
  self,
  t0,
  x0,
  dt,
) raise {
  @base.ql_require(x0.length() == 1, "1-D array required")
  @linear_algebra.Matrix::new(1, 1, fill=self.process.variance(t0, x0[0], dt))
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  @base.ql_require(x0.length() == 1 && dw.length() == 1, "1-D array required")
  @linear_algebra.QlArray::from_iter(
    [self.process.evolve(t0, x0[0], dt, dw[0])].iter(),
  )
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn apply(
  self,
  x0,
  dx,
) raise {
  @base.ql_require(x0.length() == 1 && dx.length() == 1, "1-D array required")
  @linear_algebra.QlArray::from_iter([self.process.apply(x0[0], dx[0])].iter())
}

///|
pub impl StochasticProcess for StochasticProcess1DView with fn update(self) {
  self.process.update()
}
