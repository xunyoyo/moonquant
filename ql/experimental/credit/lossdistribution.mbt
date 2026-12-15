// Ported from QuantLib v1.44 ql/experimental/credit/lossdistribution.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/lossdistribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Abstract loss distribution algorithm interface.
pub struct LossDistBase(Unit)

///|
pub fn LossDistBase::new() -> LossDistBase {
  LossDistBase(())
}

///|
pub(open) trait LossDist {
  fn base(Self) -> LossDistBase
  fn call(Self, ArrayView[Double], ArrayView[Double]) -> Distribution raise @base.QlError
  fn buckets(Self) -> Int32
  fn maximum(Self) -> Double
}

///|
/// Probability formulas shared by loss distribution algorithms.
pub struct LossDistProbability(Unit)

///|
/// Binomial probability of exactly `n` defaults using the first probability.
pub fn LossDistProbability::binomialProbabilityOfNEvents(
  n : Int32,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  @base.ql_require(
    probabilities.length() > 0,
    "probability vector must not be empty",
  )
  if n < 0 {
    return 0.0
  }
  let binomial = @distributions.BinomialDistribution::new(
    probabilities[0],
    probabilities.length().to_uint64(),
  )
  binomial.evaluate(n.to_uint64())
}

///|
/// Binomial probability of at least `n` defaults using the first probability.
pub fn LossDistProbability::binomialProbabilityOfAtLeastNEvents(
  n : Int32,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  @base.ql_require(
    probabilities.length() > 0,
    "probability vector must not be empty",
  )
  let binomial = @distributions.CumulativeBinomialDistribution::new(
    probabilities[0],
    probabilities.length().to_uint64(),
  )
  if n <= 0 {
    return 0.0
  }
  let previous = (n - 1).to_uint64()
  1.0 - binomial.evaluate(previous)
}

///|
/// Probability of exactly each possible number of default events.
pub fn LossDistProbability::probabilityOfNEvents(
  probabilities : ArrayView[Double],
) -> Array[Double] raise @base.QlError {
  let n = probabilities.length()
  let result = Array::make(n + 1, 0.0)
  result[0] = 1.0
  for j = 0; j < n; j = j + 1 {
    let previous = result.copy()
    result[0] = previous[0] * (1.0 - probabilities[j])
    for i = 1; i <= j; i = i + 1 {
      result[i] = previous[i - 1] * probabilities[j] +
        previous[i] * (1.0 - probabilities[j])
    }
    result[j + 1] = previous[j] * probabilities[j]
  }
  result
}

///|
/// Probability of exactly `n` default events.
pub fn LossDistProbability::probabilityOfNEvents_at(
  n : Int32,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  let values = LossDistProbability::probabilityOfNEvents(probabilities)
  @base.ql_require(n >= 0 && n < values.length(), "event count out of range")
  values[n]
}

///|
/// Probability of at least `n` default events.
pub fn LossDistProbability::probabilityOfAtLeastNEvents(
  n : Int32,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  let values = LossDistProbability::probabilityOfNEvents(probabilities)
  let mut total = 1.0
  for j = 0; j < n && j < values.length(); j = j + 1 {
    total -= values[j]
  }
  total
}

///|
/// Callable probability of exactly `n` default events.
pub struct ProbabilityOfNEvents {
  n_ : Int32
}

///|
pub fn ProbabilityOfNEvents::new(n : Int32) -> ProbabilityOfNEvents {
  { n_: n, }
}

///|
pub fn ProbabilityOfNEvents::call(
  self : ProbabilityOfNEvents,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  LossDistProbability::probabilityOfNEvents_at(self.n_, probabilities)
}

///|
/// Callable probability of at least `n` default events.
pub struct ProbabilityOfAtLeastNEvents {
  n_ : Int32
}

///|
pub fn ProbabilityOfAtLeastNEvents::new(
  n : Int32,
) -> ProbabilityOfAtLeastNEvents {
  { n_: n, }
}

///|
pub fn ProbabilityOfAtLeastNEvents::call(
  self : ProbabilityOfAtLeastNEvents,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  LossDistProbability::probabilityOfAtLeastNEvents(self.n_, probabilities)
}

///|
/// Callable binomial probability of at least `n` default events.
pub struct BinomialProbabilityOfAtLeastNEvents {
  n_ : Int32
}

///|
pub fn BinomialProbabilityOfAtLeastNEvents::new(
  n : Int32,
) -> BinomialProbabilityOfAtLeastNEvents {
  { n_: n, }
}

///|
pub fn BinomialProbabilityOfAtLeastNEvents::call(
  self : BinomialProbabilityOfAtLeastNEvents,
  probabilities : ArrayView[Double],
) -> Double raise @base.QlError {
  LossDistProbability::binomialProbabilityOfAtLeastNEvents(
    self.n_,
    probabilities,
  )
}

///|
/// Binomial loss distribution.
pub struct LossDistBinomial {
  n_buckets_ : Int32
  maximum_ : Double
  volume_ : Double
  mut n_ : Int32
  mut probability_ : Array[Double]
  mut excess_probability_ : Array[Double]
}

///|
pub fn LossDistBinomial::new(
  n_buckets : Int32,
  maximum : Double,
) -> LossDistBinomial {
  {
    n_buckets_: n_buckets,
    maximum_: maximum,
    // Static-storage C++ instances observe zero here, and operator() never
    // assigns this member before using it in the cap check.
    volume_: 0.0,
    n_: 0,
    probability_: [],
    excess_probability_: [],
  }
}

///|
pub fn LossDistBinomial::call_with_parameters(
  self : LossDistBinomial,
  n : Int32,
  volume : Double,
  probability : Double,
) -> Distribution raise @base.QlError {
  self.n_ = n
  self.probability_ = Array::make(n + 1, 0.0)
  let dist = Distribution::new(
    size=self.n_buckets_,
    xmin=0.0,
    xmax=self.maximum_,
  )
  let binomial = @distributions.BinomialDistribution::new(
    probability,
    n.to_uint64(),
  )
  for i = 0; i <= n; i = i + 1 {
    if self.volume_ * i.to_double() <= self.maximum_ {
      self.probability_[i] = binomial.evaluate(i.to_uint64())
      let bucket = dist.locate(volume * i.to_double())
      dist.add_density(bucket, self.probability_[i] / dist.dx(bucket))
      dist.add_average(bucket, volume * i.to_double())
    }
  }
  self.excess_probability_ = Array::make(self.n_ + 1, 0.0)
  self.excess_probability_[self.n_] = self.probability_[self.n_]
  for k = self.n_ - 1; k >= 0; k = k - 1 {
    self.excess_probability_[k] = self.excess_probability_[k + 1] +
      self.probability_[k]
  }
  dist.normalize()
  dist
}

///|
pub fn LossDistBinomial::call(
  self : LossDistBinomial,
  volumes : ArrayView[Double],
  probabilities : ArrayView[Double],
) -> Distribution raise @base.QlError {
  @base.ql_require(
    volumes.length() > 0 && probabilities.length() > 0,
    "input vectors must not be empty",
  )
  self.call_with_parameters(volumes.length(), volumes[0], probabilities[0])
}

///|
pub fn LossDistBinomial::base(_self : LossDistBinomial) -> LossDistBase {
  LossDistBase::new()
}

///|
pub fn LossDistBinomial::buckets(self : LossDistBinomial) -> Int32 {
  self.n_buckets_
}

///|
pub fn LossDistBinomial::maximum(self : LossDistBinomial) -> Double {
  self.maximum_
}

///|
pub fn LossDistBinomial::volume(self : LossDistBinomial) -> Double {
  self.volume_
}

///|
pub fn LossDistBinomial::size(self : LossDistBinomial) -> Int32 {
  self.n_
}

///|
/// Returns an independent copy of the probability vector, following K0033.
pub fn LossDistBinomial::probability(self : LossDistBinomial) -> Array[Double] {
  self.probability_.copy()
}

///|
/// Returns an independent copy of the excess probability vector, following K0033.
pub fn LossDistBinomial::excessProbability(
  self : LossDistBinomial,
) -> Array[Double] {
  self.excess_probability_.copy()
}

///|
pub impl LossDist for LossDistBinomial with fn base(_self) {
  LossDistBase::new()
}

///|
pub impl LossDist for LossDistBinomial with fn call(
  self,
  volumes,
  probabilities,
) raise @base.QlError {
  self.call(volumes, probabilities)
}

///|
pub impl LossDist for LossDistBinomial with fn buckets(self) {
  self.buckets()
}

///|
pub impl LossDist for LossDistBinomial with fn maximum(self) {
  self.maximum()
}

///|
/// Loss distribution for a homogeneous pool with varying default probabilities.
pub struct LossDistHomogeneous {
  n_buckets_ : Int32
  maximum_ : Double
  mut n_ : Int32
  mut volume_ : Double
  mut probability_ : Array[Double]
  mut excess_probability_ : Array[Double]
}

///|
pub fn LossDistHomogeneous::new(
  n_buckets : Int32,
  maximum : Double,
) -> LossDistHomogeneous {
  {
    n_buckets_: n_buckets,
    maximum_: maximum,
    n_: 0,
    volume_: 0.0,
    probability_: [],
    excess_probability_: [],
  }
}

///|
pub fn LossDistHomogeneous::call_with_volume(
  self : LossDistHomogeneous,
  volume : Double,
  probabilities : ArrayView[Double],
) -> Distribution raise @base.QlError {
  self.volume_ = volume
  self.n_ = probabilities.length()
  self.probability_ = Array::make(self.n_ + 1, 0.0)
  self.probability_[0] = 1.0
  for k = 0; k < self.n_; k = k + 1 {
    let previous = self.probability_.copy()
    self.probability_[0] = previous[0] * (1.0 - probabilities[k])
    for i = 1; i <= k; i = i + 1 {
      self.probability_[i] = previous[i - 1] * probabilities[k] +
        previous[i] * (1.0 - probabilities[k])
    }
    self.probability_[k + 1] = previous[k] * probabilities[k]
  }
  self.excess_probability_ = Array::make(self.n_ + 1, 0.0)
  self.excess_probability_[self.n_] = self.probability_[self.n_]
  for k = self.n_ - 1; k >= 0; k = k - 1 {
    self.excess_probability_[k] = self.excess_probability_[k + 1] +
      self.probability_[k]
  }
  let dist = Distribution::new(
    size=self.n_buckets_,
    xmin=0.0,
    xmax=self.maximum_,
  )
  for i = 0; i <= self.n_; i = i + 1 {
    if volume * i.to_double() <= self.maximum_ {
      let bucket = dist.locate(volume * i.to_double())
      dist.add_density(bucket, self.probability_[i] / dist.dx(bucket))
      dist.add_average(bucket, volume * i.to_double())
    }
  }
  dist.normalize()
  dist
}

///|
pub fn LossDistHomogeneous::call(
  self : LossDistHomogeneous,
  volumes : ArrayView[Double],
  probabilities : ArrayView[Double],
) -> Distribution raise @base.QlError {
  @base.ql_require(volumes.length() > 0, "volume vector must not be empty")
  self.call_with_volume(volumes[0], probabilities)
}

///|
pub fn LossDistHomogeneous::base(_self : LossDistHomogeneous) -> LossDistBase {
  LossDistBase::new()
}

///|
pub fn LossDistHomogeneous::buckets(self : LossDistHomogeneous) -> Int32 {
  self.n_buckets_
}

///|
pub fn LossDistHomogeneous::maximum(self : LossDistHomogeneous) -> Double {
  self.maximum_
}

///|
pub fn LossDistHomogeneous::size(self : LossDistHomogeneous) -> Int32 {
  self.n_
}

///|
pub fn LossDistHomogeneous::volume(self : LossDistHomogeneous) -> Double {
  self.volume_
}

///|
/// Returns an independent copy of the probability vector, following K0033.
pub fn LossDistHomogeneous::probability(
  self : LossDistHomogeneous,
) -> Array[Double] {
  self.probability_.copy()
}

///|
/// Returns an independent copy of the excess probability vector, following K0033.
pub fn LossDistHomogeneous::excessProbability(
  self : LossDistHomogeneous,
) -> Array[Double] {
  self.excess_probability_.copy()
}

///|
pub impl LossDist for LossDistHomogeneous with fn base(_self) {
  LossDistBase::new()
}

///|
pub impl LossDist for LossDistHomogeneous with fn call(
  self,
  volumes,
  probabilities,
) raise @base.QlError {
  self.call(volumes, probabilities)
}

///|
pub impl LossDist for LossDistHomogeneous with fn buckets(self) {
  self.buckets()
}

///|
pub impl LossDist for LossDistHomogeneous with fn maximum(self) {
  self.maximum()
}

///|
/// Private helper corresponding to LossDistBucketing::locateTargetBucket.
fn loss_dist_bucketing_locate_target_bucket(
  n_buckets : Int32,
  maximum : Double,
  epsilon : Double,
  loss : Double,
  i0 : Int32,
) -> Int32 raise @base.QlError {
  @base.ql_require(loss >= 0.0, "loss must be non-negative")
  let dx = maximum / n_buckets.to_double()
  for i = i0; i < n_buckets; i = i + 1 {
    if dx * i.to_double() > loss + epsilon {
      return i - 1
    }
  }
  n_buckets
}

///|
/// Loss distribution using Hull and White bucketing.
pub struct LossDistBucketing {
  n_buckets_ : Int32
  maximum_ : Double
  epsilon_ : Double
}

///|
pub fn LossDistBucketing::new(
  n_buckets : Int32,
  maximum : Double,
  epsilon~ : Double = 0.000001,
) -> LossDistBucketing {
  { n_buckets_: n_buckets, maximum_: maximum, epsilon_: epsilon, }
}

///|
pub fn LossDistBucketing::call(
  self : LossDistBucketing,
  volumes : ArrayView[Double],
  probabilities : ArrayView[Double],
) -> Distribution raise @base.QlError {
  @base.ql_require(volumes.length() == probabilities.length(), "sizes differ")
  let p = Array::make(self.n_buckets_, 0.0)
  let a = Array::make(self.n_buckets_, 0.0)
  p[0] = 1.0
  let dx = self.maximum_ / self.n_buckets_.to_double()
  for k = 1; k < self.n_buckets_; k = k + 1 {
    a[k] = dx * k.to_double() + dx / 2.0
  }
  for i = 0; i < volumes.length(); i = i + 1 {
    let loss = volumes[i]
    let probability = probabilities[i]
    for k = self.n_buckets_ - 1; k >= 0; k = k - 1 {
      if p[k] > 0.0 {
        let u = loss_dist_bucketing_locate_target_bucket(
          self.n_buckets_,
          self.maximum_,
          self.epsilon_,
          a[k] + loss,
          k,
        )
        @base.ql_require(u >= 0, "target bucket is negative")
        @base.ql_require(u >= k, "target bucket precedes source bucket")
        let dp = p[k] * probability
        if u == k {
          a[k] += probability * loss
        } else {
          if u < self.n_buckets_ {
            if dp > 0.0 {
              let f = 1.0 / (1.0 + p[u] / p[k] / probability)
              a[u] = (1.0 - f) * a[u] + f * (a[k] + loss)
            }
            p[u] += dp
          }
          p[k] -= dp
        }
      }
      @base.ql_require(
        a[k] + self.epsilon_ >= dx * k.to_double() &&
        a[k] < dx * (k + 1).to_double(),
        "bucket average out of range",
      )
    }
  }
  let dist = Distribution::new(
    size=self.n_buckets_,
    xmin=0.0,
    xmax=self.maximum_,
  )
  for i = 0; i < self.n_buckets_; i = i + 1 {
    dist.add_density(i, p[i] / dx)
    dist.add_average(i, a[i])
  }
  dist
}

///|
pub fn LossDistBucketing::base(_self : LossDistBucketing) -> LossDistBase {
  LossDistBase::new()
}

///|
pub fn LossDistBucketing::buckets(self : LossDistBucketing) -> Int32 {
  self.n_buckets_
}

///|
pub fn LossDistBucketing::maximum(self : LossDistBucketing) -> Double {
  self.maximum_
}

///|
pub impl LossDist for LossDistBucketing with fn base(_self) {
  LossDistBase::new()
}

///|
pub impl LossDist for LossDistBucketing with fn call(
  self,
  volumes,
  probabilities,
) raise @base.QlError {
  self.call(volumes, probabilities)
}

///|
pub impl LossDist for LossDistBucketing with fn buckets(self) {
  self.buckets()
}

///|
pub impl LossDist for LossDistBucketing with fn maximum(self) {
  self.maximum()
}

///|
/// Loss distribution estimated by independent Monte Carlo default events.
pub struct LossDistMonteCarlo {
  n_buckets_ : Int32
  maximum_ : Double
  simulations_ : Int32
  seed_ : Int64
  epsilon_ : Double
}

///|
pub fn LossDistMonteCarlo::new(
  n_buckets : Int32,
  maximum : Double,
  simulations : Int32,
  seed~ : Int64 = 42,
  epsilon~ : Double = 0.000001,
) -> LossDistMonteCarlo {
  {
    n_buckets_: n_buckets,
    maximum_: maximum,
    simulations_: simulations,
    seed_: seed,
    epsilon_: epsilon,
  }
}

///|
pub fn LossDistMonteCarlo::call(
  self : LossDistMonteCarlo,
  volumes : ArrayView[Double],
  probabilities : ArrayView[Double],
) -> Distribution raise @base.QlError {
  let dist = Distribution::new(
    size=self.n_buckets_,
    xmin=0.0,
    xmax=self.maximum_,
  )
  let rng = @randomnumbers.MersenneTwisterUniformRng::new(
    seed=self.seed_.to_uint64(),
  )
  for _ in 0..<self.simulations_ {
    let mut loss = 0.0
    for j = 0; j < volumes.length(); j = j + 1 {
      let draw = @randomnumbers.UniformRng::next(rng).value
      if draw <= probabilities[j] {
        loss += volumes[j]
      }
    }
    dist.add(loss + self.epsilon_)
  }
  dist.normalize()
  dist
}

///|
pub fn LossDistMonteCarlo::base(_self : LossDistMonteCarlo) -> LossDistBase {
  LossDistBase::new()
}

///|
pub fn LossDistMonteCarlo::buckets(self : LossDistMonteCarlo) -> Int32 {
  self.n_buckets_
}

///|
pub fn LossDistMonteCarlo::maximum(self : LossDistMonteCarlo) -> Double {
  self.maximum_
}

///|
pub impl LossDist for LossDistMonteCarlo with fn base(_self) {
  LossDistBase::new()
}

///|
pub impl LossDist for LossDistMonteCarlo with fn call(
  self,
  volumes,
  probabilities,
) raise @base.QlError {
  self.call(volumes, probabilities)
}

///|
pub impl LossDist for LossDistMonteCarlo with fn buckets(self) {
  self.buckets()
}

///|
pub impl LossDist for LossDistMonteCarlo with fn maximum(self) {
  self.maximum()
}
