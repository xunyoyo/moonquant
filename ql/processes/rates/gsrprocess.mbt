// Ported from QuantLib v1.44 ql/processes/gsrprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/gsrprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2015 Peter Caspers

///|
/// One-factor GSR process under a T-forward measure.
pub struct GsrProcess {
  priv base : ForwardMeasureProcess1DBase
  priv core : GsrProcessCore
  priv reference_date : @time.Date?
  priv day_counter : @time.DayCounter
}

///|
/// Creates a GSR process with piecewise constant volatility and reversion.
pub fn GsrProcess::new(
  times : @linear_algebra.QlArray,
  vols : @linear_algebra.QlArray,
  reversions : @linear_algebra.QlArray,
  forward_measure_time~ : Double = 60.0,
  reference_date~ : @time.Date? = None,
  day_counter~ : @time.DayCounter = @time.DayCounter::new(),
) -> GsrProcess raise @base.QlError {
  let core = GsrProcessCore::new(times, vols, reversions, forward_measure_time~)
  {
    base: ForwardMeasureProcess1DBase::new(forward_measure_time~),
    core,
    reference_date,
    day_counter,
  }
}

///|
/// Clears cached analytic results.
pub fn GsrProcess::flushCache(self : GsrProcess) -> Unit {
  self.core.flushCache()
}

///|
/// Returns the volatility at time t.
pub fn GsrProcess::sigma(self : GsrProcess, t : Double) -> Double {
  self.core.sigma(t)
}

///|
/// Returns the mean reversion at time t.
pub fn GsrProcess::reversion(self : GsrProcess, t : Double) -> Double {
  self.core.reversion(t)
}

///|
/// Returns the accumulated variance adjustment y(t).
pub fn GsrProcess::y(
  self : GsrProcess,
  t : Double,
) -> Double raise @base.QlError {
  self.check_time(t)
  self.core.y(t)
}

///|
/// Returns the bond loading G(t,T).
#alias(G)
pub fn GsrProcess::g(
  self : GsrProcess,
  t : Double,
  maturity : Double,
  _x : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    maturity >= t,
    "G(t,T) should be called with T not less than t",
  )
  self.check_time(maturity)
  self.core.g(t, maturity)
}

///|
fn GsrProcess::check_time(
  self : GsrProcess,
  t : Double,
) -> Unit raise @base.QlError {
  let horizon = self.base.forward_measure_time
  @base.ql_require(
    t >= 0.0 && t <= horizon,
    "time must be non-negative and no greater than forward measure time",
  )
}

///|
pub impl @observe.Observable for GsrProcess with fn node(self) {
  @processes.StochasticProcess1DBase::node(self.base.process_base())
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn base_1d(self) {
  self.base.process_base()
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn x0(_) {
  0.0
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn drift(self, t, x) {
  self.check_time(t)
  self.core.y(t) -
  self.core.g(t, self.base.forward_measure_time) *
  self.core.sigma(t) *
  self.core.sigma(t) -
  self.core.reversion(t) * x
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn diffusion(
  self,
  t,
  _x,
) {
  self.check_time(t)
  self.core.sigma(t)
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn expectation(
  self,
  t0,
  x0,
  dt,
) {
  self.check_time(t0 + dt)
  self.core.expectation_x0dep_part(t0, x0, dt) +
  self.core.expectation_rn_part(t0, dt) +
  self.core.expectation_tf_part(t0, dt)
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn std_deviation(
  self,
  t0,
  x0,
  dt,
) {
  self.core.variance(t0, dt).sqrt()
}

///|
pub impl @processes.StochasticProcess1D for GsrProcess with fn variance(
  self,
  t0,
  _x0,
  dt,
) {
  self.check_time(t0 + dt)
  self.core.variance(t0, dt)
}

///|
pub impl ForwardMeasureProcess1D for GsrProcess with fn forward_measure_base(
  self,
) {
  self.base
}

///|
pub impl ForwardMeasureProcess1D for GsrProcess with fn setForwardMeasureTime(
  self,
  time,
) {
  self.core.flushCache()
  ForwardMeasureProcess1D::setForwardMeasureTime(self, time)
}

///|
pub fn GsrProcess::time(
  self : GsrProcess,
  date : @time.Date,
) -> Double raise @base.QlError {
  @base.ql_require(
    self.reference_date is Some(_) && !self.day_counter.empty(),
    "time cannot be computed without reference date and day counter",
  )
  match self.reference_date {
    Some(reference_date) => self.day_counter.year_fraction(reference_date, date)
    None =>
      @base.ql_fail(
        "time cannot be computed without reference date and day counter",
      )
  }
}
