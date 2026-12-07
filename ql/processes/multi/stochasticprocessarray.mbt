// Ported from QuantLib v1.44 ql/processes/stochasticprocessarray.hpp.
// Ported from QuantLib v1.44 ql/processes/stochasticprocessarray.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2005 StatPro Italia srl

///|
/// Correlated collection of one-dimensional stochastic processes.
pub struct StochasticProcessArray {
  processes_ : Array[&@processes.StochasticProcess1D]
  sqrt_correlation_ : @linear_algebra.Matrix
  base : @processes.StochasticProcessBase
}

///|
pub fn StochasticProcessArray::new(
  processes : ArrayView[&@processes.StochasticProcess1D],
  correlation : @linear_algebra.Matrix,
) -> StochasticProcessArray raise @base.QlError {
  let sqrt_correlation = @optimization.pseudoSqrt(
    correlation,
    salvaging_algorithm=@optimization.SalvagingAlgorithmType::Spectral,
  )
  @base.ql_require(!processes.is_empty(), "no processes given")
  @base.ql_require(
    correlation.rows() == processes.length(),
    "mismatch between number of processes and size of correlation matrix",
  )
  let base = @processes.StochasticProcessBase::new()
  let process_array = Array::from_iter(processes.iter())
  for process in process_array {
    base.node().register_with(@observe.Observable::node(process))
  }
  { processes_: process_array, sqrt_correlation_: sqrt_correlation, base, }
}

///|
impl @observe.Observable for StochasticProcessArray with fn node(self) {
  self.base.node()
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn base(
  self,
) {
  self.base
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn size(
  self,
) {
  StochasticProcessArray::size(self)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn initial_values(
  self,
) raise {
  StochasticProcessArray::initial_values(self)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn drift(
  self,
  t,
  x,
) raise {
  StochasticProcessArray::drift(self, t, x)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn diffusion(
  self,
  t,
  x,
) raise {
  StochasticProcessArray::diffusion(self, t, x)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn expectation(
  self,
  t0,
  x0,
  dt,
) raise {
  StochasticProcessArray::expectation(self, t0, x0, dt)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn std_deviation(
  self,
  t0,
  x0,
  dt,
) raise {
  StochasticProcessArray::std_deviation(self, t0, x0, dt)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn covariance(
  self,
  t0,
  x0,
  dt,
) raise {
  StochasticProcessArray::covariance(self, t0, x0, dt)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn apply(
  self,
  x0,
  dx,
) raise {
  StochasticProcessArray::apply(self, x0, dx)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn evolve(
  self,
  t0,
  x0,
  dt,
  dw,
) raise {
  StochasticProcessArray::evolve(self, t0, x0, dt, dw)
}

///|
pub impl @processes.StochasticProcess for StochasticProcessArray with fn time(
  self,
  date,
) raise {
  StochasticProcessArray::time(self, date)
}

///|
pub fn StochasticProcessArray::size(self : StochasticProcessArray) -> Int32 {
  self.processes_.length()
}

///|
pub fn StochasticProcessArray::initial_values(
  self : StochasticProcessArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(self.size())
  for i in 0..<self.size() {
    result.set(i, self.processes_[i].x0())
  }
  result
}

///|
pub fn StochasticProcessArray::drift(
  self : StochasticProcessArray,
  t : Double,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(self.size())
  for i in 0..<self.size() {
    result.set(i, self.processes_[i].drift(t, x[i]))
  }
  result
}

///|
pub fn StochasticProcessArray::expectation(
  self : StochasticProcessArray,
  t0 : Double,
  x0 : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(self.size())
  for i in 0..<self.size() {
    result.set(i, self.processes_[i].expectation(t0, x0[i], dt))
  }
  result
}

///|
fn scale_rows(
  matrix : @linear_algebra.Matrix,
  scales : Array[Double],
) -> @linear_algebra.Matrix {
  for i in 0..<matrix.rows() {
    for j in 0..<matrix.columns() {
      matrix.set((i, j), matrix[(i, j)] * scales[i])
    }
  }
  matrix
}

///|
pub fn StochasticProcessArray::diffusion(
  self : StochasticProcessArray,
  t : Double,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.Matrix raise @base.QlError {
  let scales = Array::make(self.size(), 0.0)
  for i in 0..<self.size() {
    scales[i] = self.processes_[i].diffusion(t, x[i])
  }
  scale_rows(self.sqrt_correlation_.copy(), scales)
}

///|
pub fn StochasticProcessArray::std_deviation(
  self : StochasticProcessArray,
  t0 : Double,
  x0 : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let scales = Array::make(self.size(), 0.0)
  for i in 0..<self.size() {
    scales[i] = self.processes_[i].std_deviation(t0, x0[i], dt)
  }
  scale_rows(self.sqrt_correlation_.copy(), scales)
}

///|
pub fn StochasticProcessArray::covariance(
  self : StochasticProcessArray,
  t0 : Double,
  x0 : @linear_algebra.QlArray,
  dt : Double,
) -> @linear_algebra.Matrix raise @base.QlError {
  let standard_deviation = self.std_deviation(t0, x0, dt)
  standard_deviation.mul_checked(@linear_algebra.transpose(standard_deviation))
}

///|
pub fn StochasticProcessArray::evolve(
  self : StochasticProcessArray,
  t0 : Double,
  x0 : @linear_algebra.QlArray,
  dt : Double,
  dw : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let correlated_dw = self.sqrt_correlation_.mul_vector(dw)
  let result = @linear_algebra.QlArray::new(self.size())
  for i in 0..<self.size() {
    result.set(i, self.processes_[i].evolve(t0, x0[i], dt, correlated_dw[i]))
  }
  result
}

///|
pub fn StochasticProcessArray::apply(
  self : StochasticProcessArray,
  x0 : @linear_algebra.QlArray,
  dx : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  let result = @linear_algebra.QlArray::new(self.size())
  for i in 0..<self.size() {
    result.set(i, self.processes_[i].apply(x0[i], dx[i]))
  }
  result
}

///|
pub fn StochasticProcessArray::time(
  self : StochasticProcessArray,
  date : @time.Date,
) -> Double raise @base.QlError {
  self.processes_[0].time(date)
}

///|
pub fn StochasticProcessArray::process(
  self : StochasticProcessArray,
  i : Int32,
) -> &@processes.StochasticProcess1D {
  self.processes_[i]
}

///|
pub fn StochasticProcessArray::correlation(
  self : StochasticProcessArray,
) -> @linear_algebra.Matrix raise @base.QlError {
  self.sqrt_correlation_.mul_checked(
    @linear_algebra.transpose(self.sqrt_correlation_),
  )
}
