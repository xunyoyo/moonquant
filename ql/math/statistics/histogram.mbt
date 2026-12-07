// Ported from QuantLib v1.44 ql/math/statistics/histogram.hpp.
// Ported from QuantLib v1.44 ql/math/statistics/histogram.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Gang Liang

///|
pub(all) enum Algorithm {
  None
  Sturges
  FD
  Scott
  // QuantLib stores Algorithm(-1) in a default-constructed histogram.
  Unspecified
}

///|
pub struct Histogram {
  priv mut data_ : Array[Double]
  priv mut bins_ : Int32
  priv algorithm_ : Algorithm
  priv mut breaks_ : Array[Double]
  priv mut counts_ : Array[Int32]
  priv mut frequency_ : Array[Double]
}

///|
pub fn Histogram::new() -> Self {
  Histogram::init(Unspecified)
}

///|
fn Histogram::init(algorithm : Algorithm) -> Self {
  {
    data_: [],
    bins_: 0,
    algorithm_: algorithm,
    breaks_: [],
    counts_: [],
    frequency_: [],
  }
}

///|
pub fn Histogram::with_bins(
  data : ArrayView[Double],
  breaks : Int32,
) -> Self raise @base.QlError {
  let result = Histogram::init(None)
  result.data_ = data.to_owned()
  result.bins_ = breaks + 1
  result.calculate()
  result
}

///|
pub fn Histogram::with_algorithm(
  data : ArrayView[Double],
  algorithm : Algorithm,
) -> Self raise @base.QlError {
  let result = Histogram::init(algorithm)
  result.data_ = data.to_owned()
  result.calculate()
  result
}

///|
pub fn Histogram::with_breaks(
  data : ArrayView[Double],
  breaks : ArrayView[Double],
) -> Self raise @base.QlError {
  let result = Histogram::init(None)
  result.data_ = data.to_owned()
  result.breaks_ = breaks.to_owned()
  result.bins_ = result.breaks_.length() + 1
  result.calculate()
  result
}

///|
pub fn Histogram::bins(self : Histogram) -> Int32 {
  self.bins_
}

///|
// K0033: return a copy so callers cannot mutate the histogram's breaks.
pub fn Histogram::breaks(self : Histogram) -> Array[Double] {
  self.breaks_.copy()
}

///|
pub fn Histogram::algorithm(self : Histogram) -> Algorithm {
  self.algorithm_
}

///|
pub fn Histogram::empty(self : Histogram) -> Bool {
  self.bins_ == 0
}

///|
pub fn Histogram::counts(self : Histogram, index : Int32) -> Int32 {
  self.counts_[index]
}

///|
pub fn Histogram::frequency(self : Histogram, index : Int32) -> Double {
  self.frequency_[index]
}

///|
fn histogram_quantile(
  samples : Array[Double],
  probability : Double,
) -> Double raise @base.QlError {
  let n = samples.length()
  @base.ql_require(
    probability >= 0.0 && probability <= 1.0,
    "Probability has to be in [0,1].",
  )
  @base.ql_require(n > 0, "The sample size has to be positive.")
  if n == 1 {
    samples[0]
  } else {
    let a = 1.0 / 3.0
    let b = 2.0 * a / (n.to_double() + a)
    if probability < b {
      samples.fold(init=samples[0], fn(minimum, value) {
        if minimum < value {
          minimum
        } else {
          value
        }
      })
    } else if probability > 1.0 - b {
      samples.fold(init=samples[0], fn(maximum, value) {
        if maximum > value {
          maximum
        } else {
          value
        }
      })
    } else {
      let index = @core_math.floor((n.to_double() + a) * probability + a).to_int()
      let sorted = samples.copy()
      sorted.sort()
      let weight = n.to_double() * probability + a - index.to_double()
      (1.0 - weight) * sorted[index - 1] + weight * sorted[index]
    }
  }
}

///|
fn Histogram::calculate(self : Histogram) -> Unit raise @base.QlError {
  @base.ql_require(!self.data_.is_empty(), "no data given")
  let minimum = self.data_.fold(init=self.data_[0], fn(a, b) {
    if a < b {
      a
    } else {
      b
    }
  })
  let maximum = self.data_.fold(init=self.data_[0], fn(a, b) {
    if a > b {
      a
    } else {
      b
    }
  })
  if self.bins_ == 0 {
    match self.algorithm_ {
      Sturges =>
        self.bins_ = @core_math.ceil(
          @core_math.ln(self.data_.length().to_double()) / @core_math.ln(2.0) +
          1.0,
        ).to_int()
      FD => {
        let q1 = histogram_quantile(self.data_, 0.25)
        let q3 = histogram_quantile(self.data_, 0.75)
        let width = 2.0 *
          (q3 - q1) *
          @core_math.pow(self.data_.length().to_double(), -1.0 / 3.0)
        self.bins_ = @core_math.ceil((maximum - minimum) / width).to_int()
      }
      Scott => {
        let summary = IncrementalStatistics::new()
        for value in self.data_ {
          summary.add(value)
        }
        let width = 3.5 *
          summary.variance().sqrt() *
          @core_math.pow(self.data_.length().to_double(), -1.0 / 3.0)
        self.bins_ = @core_math.ceil((maximum - minimum) / width).to_int()
      }
      None => @base.ql_fail("a bin-partition algorithm is required")
      Unspecified => @base.ql_fail("unknown bin-partition algorithm")
    }
    if self.bins_ < 1 {
      self.bins_ = 1
    }
  }
  if self.breaks_.is_empty() {
    let width = (maximum - minimum) / self.bins_.to_double()
    self.breaks_ = []
    for i in 0..<(self.bins_ - 1) {
      self.breaks_.push(minimum + (i + 1).to_double() * width)
    }
  } else {
    self.breaks_.sort()
    let unique = []
    for value in self.breaks_ {
      if unique.is_empty() ||
        !@math.close_enough(unique[unique.length() - 1], value) {
        unique.push(value)
      }
    }
    self.breaks_ = unique
  }
  self.counts_ = Array::make(self.bins_, 0)
  for value in self.data_ {
    let mut placed = false
    for i in 0..<self.breaks_.length() {
      if !placed && value < self.breaks_[i] {
        self.counts_[i] += 1
        placed = true
      }
    }
    if !placed {
      self.counts_[self.bins_ - 1] += 1
    }
  }
  self.frequency_ = self.counts_.map(fn(count) {
    count.to_double() / self.data_.length().to_double()
  })
}
