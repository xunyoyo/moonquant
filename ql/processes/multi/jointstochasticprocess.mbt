// Ported from QuantLib v1.44 ql/processes/jointstochasticprocess.hpp.
// Ported from QuantLib v1.44 ql/processes/jointstochasticprocess.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007, 2008 Klaus Spanderen

///|
/// Shared state for a joint process. The C++ protected members `l_` and
/// `slice` are public here so implementations in other packages can derive
/// from the joint process trait.
pub struct JointStochasticProcessBase {
  process : @processes.StochasticProcessBase
  constituents_ : Array[&@processes.StochasticProcess]
  size_ : Int32
  factors_ : Int32
  model_factors_ : Int32
  vsize_ : Array[Int32]
  vfactors_ : Array[Int32]
  mut correlation_cache : @sorted_map.SortedMap[
    (Double, Double),
    @linear_algebra.Matrix,
  ]
}

///|
pub fn JointStochasticProcessBase::new(
  constituents : ArrayView[&@processes.StochasticProcess],
  factors~ : Int32 = @base.null(),
) -> JointStochasticProcessBase raise @base.QlError {
  let constituents_ = Array::from_iter(constituents.iter())
  let process = @processes.StochasticProcessBase::new()
  for constituent in constituents_ {
    process.node().register_with(@observe.Observable::node(constituent))
  }
  let vsize = Array::make(constituents_.length() + 1, 0)
  let vfactors = Array::make(constituents_.length() + 1, 0)
  let mut size = 0
  let mut model_factors = 0
  for i in 0..<constituents_.length() {
    vsize[i] = size
    vfactors[i] = model_factors
    size += constituents_[i].size()
    model_factors += constituents_[i].factors()
  }
  vsize[constituents_.length()] = size
  vfactors[constituents_.length()] = model_factors
  let factors = if @base.is_null(factors) { model_factors } else { factors }
  @base.ql_require(factors <= size, "too many factors given")
  {
    process,
    constituents_,
    size_: size,
    factors_: factors,
    model_factors_: model_factors,
    vsize_: vsize,
    vfactors_: vfactors,
    correlation_cache: @sorted_map.SortedMap([]),
  }
}

///|
pub fn JointStochasticProcessBase::process_base(
  self : JointStochasticProcessBase,
) -> @processes.StochasticProcessBase {
  self.process
}

///|
pub fn JointStochasticProcessBase::slice(
  self : JointStochasticProcessBase,
  x : @linear_algebra.QlArray,
  i : Int32,
) -> @linear_algebra.QlArray raise @base.QlError {
  let start = self.vsize_[i]
  let end = self.vsize_[i + 1]
  @base.ql_require(start >= 0 && end <= x.length(), "slice is out of range")
  let result = @linear_algebra.QlArray::new(end - start)
  for j in start..<end {
    result.set(j - start, x[j])
  }
  result
}

///|
pub fn JointStochasticProcessBase::constituents(
  self : JointStochasticProcessBase,
) -> Array[&@processes.StochasticProcess] {
  // Return a copy for the C++ const-reference accessor, see K0033.
  Array::from_iter(self.constituents_.iter())
}

///|
/// Multi-model stochastic process used by hybrid models.
pub(open) trait JointStochasticProcess: @processes.StochasticProcess {
  fn joint_base(Self) -> JointStochasticProcessBase
  fn base(Self) -> @processes.StochasticProcessBase = _
  fn node(Self) -> @observe.Node = _
  fn constituents(Self) -> Array[&@processes.StochasticProcess] = _
  fn size(Self) -> Int32 = _
  fn factors(Self) -> Int32 = _
  fn initial_values(Self) -> @linear_algebra.QlArray raise @base.QlError = _
  fn drift(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.QlArray raise @base.QlError = _
  fn diffusion(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError = _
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
  fn pre_evolve(
    Self,
    Double,
    @linear_algebra.QlArray,
    Double,
    @linear_algebra.QlArray,
  ) -> Unit raise @base.QlError
  fn post_evolve(
    Self,
    Double,
    @linear_algebra.QlArray,
    Double,
    @linear_algebra.QlArray,
    @linear_algebra.QlArray,
  ) -> @linear_algebra.QlArray raise @base.QlError
  fn numeraire(Self, Double, @linear_algebra.QlArray) -> Double raise @base.QlError
  fn correlation_is_state_dependent(Self) -> Bool
  fn cross_model_correlation(Self, Double, @linear_algebra.QlArray) -> @linear_algebra.Matrix raise @base.QlError
}

///|
impl JointStochasticProcess with fn base(self) {
  self.joint_base().process_base()
}

///|
impl JointStochasticProcess with fn node(self) {
  @observe.Observable::node(self)
}

///|
impl JointStochasticProcess with fn constituents(self) {
  self.joint_base().constituents()
}

///|
impl JointStochasticProcess with fn size(self) {
  self.joint_base().size_
}

///|
impl JointStochasticProcess with fn factors(self) {
  self.joint_base().factors_
}

///|
impl JointStochasticProcess with fn initial_values(self) raise {
  let base = self.joint_base()
  let result = @linear_algebra.QlArray::new(base.size_)
  for i in 0..<base.constituents_.length() {
    let values = base.constituents_[i].initial_values()
    for j in 0..<values.length() {
      result.set(base.vsize_[i] + j, values[j])
    }
  }
  result
}

///|
impl JointStochasticProcess with fn drift(self, t, x) raise {
  let base = self.joint_base()
  let result = @linear_algebra.QlArray::new(base.size_)
  for i in 0..<base.constituents_.length() {
    let values = base.constituents_[i].drift(t, base.slice(x, i))
    for j in 0..<values.length() {
      result.set(base.vsize_[i] + j, values[j])
    }
  }
  result
}

///|
impl JointStochasticProcess with fn expectation(self, t0, x0, dt) raise {
  let base = self.joint_base()
  let result = @linear_algebra.QlArray::new(base.size_)
  for i in 0..<base.constituents_.length() {
    let values = base.constituents_[i].expectation(t0, base.slice(x0, i), dt)
    for j in 0..<values.length() {
      result.set(base.vsize_[i] + j, values[j])
    }
  }
  result
}

///|
impl JointStochasticProcess with fn covariance(self, t0, x0, dt) raise {
  let base = self.joint_base()
  let result = @linear_algebra.Matrix::new(base.size_, base.size_)
  for model in 0..<base.constituents_.length() {
    let vs = base.vsize_[model]
    let cov = base.constituents_[model].covariance(
      t0,
      base.slice(x0, model),
      dt,
    )
    for i in 0..<cov.rows() {
      for j in 0..<cov.columns() {
        result.set((vs + i, vs + j), cov[(i, j)])
      }
    }
  }
  let volatility = result.diagonal().sqrt()
  let cross = self.cross_model_correlation(t0, x0)
  for i in 0..<base.size_ {
    for j in 0..<base.size_ {
      result.set(
        (i, j),
        result[(i, j)] + cross[(i, j)] * volatility[i] * volatility[j],
      )
    }
  }
  result
}

///|
impl JointStochasticProcess with fn std_deviation(self, t0, x0, dt) raise {
  @optimization.pseudoSqrt(JointStochasticProcess::covariance(self, t0, x0, dt))
}

///|
impl JointStochasticProcess with fn diffusion(self, t, x) raise {
  let covariance = JointStochasticProcess::covariance(self, t, x, 0.001)
  @optimization.pseudoSqrt(covariance.div_scalar(0.001))
}

///|
impl JointStochasticProcess with fn apply(self, x0, dx) raise {
  let base = self.joint_base()
  let result = @linear_algebra.QlArray::new(base.size_)
  for i in 0..<base.constituents_.length() {
    let values = base.constituents_[i].apply(
      base.slice(x0, i),
      base.slice(dx, i),
    )
    for j in 0..<values.length() {
      result.set(base.vsize_[i] + j, values[j])
    }
  }
  result
}

///|
impl JointStochasticProcess with fn evolve(self, t0, x0, dt, dw) raise {
  let base = self.joint_base()
  let key = (t0, dt)
  let mut dv = @linear_algebra.QlArray::new(base.model_factors_)
  if self.correlation_is_state_dependent() ||
    !base.correlation_cache.contains(key) {
    let cov = JointStochasticProcess::covariance(self, t0, x0, dt)
    let sqrt_diag = cov.diagonal().sqrt()
    for i in 0..<cov.rows() {
      for j in i..<cov.columns() {
        let div = sqrt_diag[i] * sqrt_diag[j]
        let value = if div > 0.0 { cov[(i, j)] / div } else { 0.0 }
        cov.set((i, j), value)
        cov.set((j, i), value)
      }
    }
    let diff = @linear_algebra.Matrix::new(base.size_, base.model_factors_)
    for model in 0..<base.constituents_.length() {
      let vs = base.vsize_[model]
      let vf = base.vfactors_[model]
      let std_dev = base.constituents_[model].std_deviation(
        t0,
        base.slice(x0, model),
        dt,
      )
      for i in 0..<std_dev.rows() {
        let mut norm_squared = 0.0
        for j in 0..<std_dev.columns() {
          norm_squared = norm_squared + std_dev[(i, j)] * std_dev[(i, j)]
        }
        let vol = norm_squared.sqrt()
        for j in 0..<std_dev.columns() {
          let value = if vol > 0.0 {
            std_dev[(i, j)] / vol
          } else {
            100.0 * i.to_double() * @base.QL_EPSILON
          }
          std_dev.set((i, j), value)
        }
      }
      let svd = @linear_algebra.SVD::new(std_dev)
      let singular_values = svd.singularValues()
      let w = @linear_algebra.Matrix::new(
        singular_values.length(),
        singular_values.length(),
      )
      for i in 0..<singular_values.length() {
        if singular_values[i].abs() > @base.QL_EPSILON.sqrt() {
          w.set((i, i), 1.0 / singular_values[i])
        }
      }
      let inverse = svd
        .u()
        .mul_checked(w)
        .mul_checked(@linear_algebra.transpose(svd.v()))
      for i in 0..<inverse.rows() {
        for j in 0..<inverse.columns() {
          diff.set((vs + i, vf + j), inverse[(i, j)])
        }
      }
    }
    let root = @optimization.rankReducedSqrt(
      cov,
      base.factors_,
      1.0,
      salvaging_algorithm=@optimization.SalvagingAlgorithmType::Spectral,
    )
    let padded_root = if root.columns() < base.factors_ {
      let padded = @linear_algebra.Matrix::new(base.size_, base.factors_)
      for i in 0..<root.rows() {
        for j in 0..<root.columns() {
          padded.set((i, j), root[(i, j)])
        }
      }
      padded
    } else {
      root
    }
    let transform = @linear_algebra.transpose(diff).mul_checked(padded_root)
    if !self.correlation_is_state_dependent() {
      base.correlation_cache.set(key, transform)
    }
    dv = transform.mul_vector(dw)
  } else if !self.correlation_is_state_dependent() {
    dv = base.correlation_cache.get(key).unwrap().mul_vector(dw)
  }
  self.pre_evolve(t0, x0, dt, dv)
  let result = @linear_algebra.QlArray::new(base.size_)
  for model in 0..<base.constituents_.length() {
    let process = base.constituents_[model]
    let dz = @linear_algebra.QlArray::new(process.factors())
    let x = base.slice(x0, model)
    for j in 0..<process.factors() {
      dz.set(j, dv[base.vfactors_[model] + j])
    }
    let values = process.evolve(t0, x, dt, dz)
    for j in 0..<values.length() {
      result.set(base.vsize_[model] + j, values[j])
    }
  }
  self.post_evolve(t0, x0, dt, dv, result)
}

///|
impl JointStochasticProcess with fn time(self, date) raise {
  let base = self.joint_base()
  @base.ql_require(!base.constituents_.is_empty(), "process list is empty")
  base.constituents_[0].time(date)
}

///|
impl JointStochasticProcess with fn update(self) {
  self.joint_base().correlation_cache.clear()
  @processes.StochasticProcess::update(self)
}
