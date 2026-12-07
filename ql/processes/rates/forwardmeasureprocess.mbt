// Ported from QuantLib v1.44 ql/processes/forwardmeasureprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/forwardmeasureprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Banca Profilo S.p.A.

///|
/// State for a forward-measure multidimensional process.
pub struct ForwardMeasureProcessBase {
  process : @processes.StochasticProcessBase
  mut forward_measure_time : Double
}

///|
/// Creates the state used by a forward-measure process implementation.
pub fn ForwardMeasureProcessBase::new(
  forward_measure_time~ : Double = 0.0,
  discretization~ : &@processes.StochasticProcessDiscretization? = None,
) -> ForwardMeasureProcessBase {
  {
    process: @processes.StochasticProcessBase::new(discretization~),
    forward_measure_time,
  }
}

///|
/// Returns the parent stochastic-process state.
pub fn ForwardMeasureProcessBase::process_base(
  self : ForwardMeasureProcessBase,
) -> @processes.StochasticProcessBase {
  self.process
}

///|
/// Abstract multidimensional process whose dynamics use a forward measure.
pub(open) trait ForwardMeasureProcess: @processes.StochasticProcess {
  fn forward_measure_base(Self) -> ForwardMeasureProcessBase
  fn getForwardMeasureTime(Self) -> Double = _
  fn setForwardMeasureTime(Self, Double) -> Unit = _
}

///|
impl ForwardMeasureProcess with fn getForwardMeasureTime(self) {
  self.forward_measure_base().forward_measure_time
}

///|
impl ForwardMeasureProcess with fn setForwardMeasureTime(self, time) {
  self.forward_measure_base().forward_measure_time = time
  self.update()
}

///|
/// State for a forward-measure one-dimensional process.
pub struct ForwardMeasureProcess1DBase {
  process : @processes.StochasticProcess1DBase
  mut forward_measure_time : Double
}

///|
/// Creates the state used by a one-dimensional forward-measure process.
pub fn ForwardMeasureProcess1DBase::new(
  forward_measure_time~ : Double = 0.0,
  discretization~ : &@processes.StochasticProcess1DDiscretization? = None,
) -> ForwardMeasureProcess1DBase {
  {
    process: @processes.StochasticProcess1DBase::new(discretization~),
    forward_measure_time,
  }
}

///|
/// Returns the parent one-dimensional process state.
pub fn ForwardMeasureProcess1DBase::process_base(
  self : ForwardMeasureProcess1DBase,
) -> @processes.StochasticProcess1DBase {
  self.process
}

///|
/// Abstract one-dimensional process whose dynamics use a forward measure.
pub(open) trait ForwardMeasureProcess1D: @processes.StochasticProcess1D {
  fn forward_measure_base(Self) -> ForwardMeasureProcess1DBase
  fn getForwardMeasureTime(Self) -> Double = _
  fn setForwardMeasureTime(Self, Double) -> Unit = _
}

///|
impl ForwardMeasureProcess1D with fn getForwardMeasureTime(self) {
  self.forward_measure_base().forward_measure_time
}

///|
impl ForwardMeasureProcess1D with fn setForwardMeasureTime(self, time) {
  self.forward_measure_base().forward_measure_time = time
  self.update()
}
