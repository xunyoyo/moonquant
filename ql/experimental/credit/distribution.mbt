// Ported from QuantLib v1.44 ql/experimental/credit/distribution.hpp.
// Ported from QuantLib v1.44 ql/experimental/credit/distribution.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Roland Lichters

///|
/// Discretized probability density and cumulative probability.
pub struct Distribution {
  priv mut size_ : Int32
  priv mut xmin_ : Double
  priv mut xmax_ : Double
  priv count_ : Array[Int32]
  priv x_ : Array[Double]
  priv dx_ : Array[Double]
  priv mut density_ : Array[Double]
  priv cumulative_density_ : Array[Double]
  priv mut excess_probability_ : Array[Double]
  priv mut cumulative_excess_probability_ : Array[Double]
  priv average_ : Array[Double]
  priv mut overflow_ : Int32
  priv mut underflow_ : Int32
  priv mut is_normalized_ : Bool
}

///|
/// Create a distribution, or an empty distribution when all arguments are omitted.
pub fn Distribution::new(
  size? : Int32,
  xmin? : Double,
  xmax? : Double,
) -> Distribution raise @base.QlError {
  match (size, xmin, xmax) {
    (None, None, None) =>
      {
        size_: 0,
        xmin_: 0.0,
        xmax_: 0.0,
        count_: [],
        x_: [],
        dx_: [],
        density_: [],
        cumulative_density_: [],
        excess_probability_: [],
        cumulative_excess_probability_: [],
        average_: [],
        overflow_: 0,
        underflow_: 0,
        is_normalized_: false,
      }
    (Some(bucket_count), Some(minimum), Some(maximum)) => {
      @base.ql_require(bucket_count > 0, "number of buckets must be positive")
      let result = Distribution::new()
      result.size_ = bucket_count
      result.xmin_ = minimum
      result.xmax_ = maximum
      for i = 0; i < bucket_count; i = i + 1 {
        result.count_.push(0)
        result.x_.push(0.0)
        result.dx_.push(0.0)
        result.density_.push(0.0)
        result.cumulative_density_.push(0.0)
        result.excess_probability_.push(0.0)
        result.cumulative_excess_probability_.push(0.0)
        result.average_.push(0.0)
        result.dx_[i] = (maximum - minimum) / bucket_count.to_double()
        result.x_[i] = if i == 0 {
          minimum
        } else {
          result.x_[i - 1] + result.dx_[i - 1]
        }
      }
      result.dx_[bucket_count - 1] = maximum - result.x_[bucket_count - 1]
      result
    }
    _ =>
      @base.ql_fail(
        "bucket count, minimum, and maximum must be provided together",
      )
  }
}

///|
/// Number of buckets.
pub fn Distribution::size(self : Distribution) -> Int32 {
  self.size_
}

///|
/// Coordinate of the left edge of a bucket.
pub fn Distribution::x(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.x_[bucket]
}

///|
/// Mutable bucket coordinates, matching the non-const vector reference in C++.
pub fn Distribution::x_values(self : Distribution) -> Array[Double] {
  self.x_
}

///|
/// Width of a bucket.
pub fn Distribution::dx(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.dx_[bucket]
}

///|
/// Mutable bucket widths, matching the non-const vector reference in C++.
pub fn Distribution::dx_values(self : Distribution) -> Array[Double] {
  self.dx_
}

///|
/// Width of the bucket containing a coordinate.
pub fn Distribution::dx_at(
  self : Distribution,
  coordinate : Double,
) -> Double raise @base.QlError {
  let index = self.locate(coordinate)
  self.dx_[index]
}

///|
/// Index of the grid point to the left of a coordinate.
pub fn Distribution::locate(
  self : Distribution,
  coordinate : Double,
) -> Int32 raise @base.QlError {
  @base.ql_require(self.size_ > 0, "distribution is empty")
  let lower = self.x_[0]
  let upper = self.x_[self.size_ - 1] + self.dx_[self.size_ - 1]
  @base.ql_require(
    (coordinate >= lower || @math.close(coordinate, lower)) &&
    (coordinate <= upper || @math.close(coordinate, upper)),
    "coordinate out of range",
  )
  for i = 0; i < self.size_; i = i + 1 {
    if self.x_[i] > coordinate {
      return i - 1
    }
  }
  self.size_ - 1
}

///|
pub fn Distribution::add(self : Distribution, value : Double) -> Unit {
  self.is_normalized_ = false
  if value < self.x_[0] {
    self.underflow_ = self.underflow_ + 1
  } else {
    for i = 0; i < self.size_; i = i + 1 {
      if self.x_[i] + self.dx_[i] > value {
        self.count_[i] = self.count_[i] + 1
        self.average_[i] = self.average_[i] + value
        return
      }
    }
    self.overflow_ = self.overflow_ + 1
  }
}

///|
pub fn Distribution::add_density(
  self : Distribution,
  bucket : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.is_normalized_ = false
  self.density_[bucket] = self.density_[bucket] + value
}

///|
pub fn Distribution::add_average(
  self : Distribution,
  bucket : Int32,
  value : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.is_normalized_ = false
  self.average_[bucket] = self.average_[bucket] + value
}

///|
pub fn Distribution::normalize(self : Distribution) -> Unit {
  if self.is_normalized_ {
    return
  }
  let mut total_count = self.underflow_ + self.overflow_
  for i = 0; i < self.size_; i = i + 1 {
    total_count = total_count + self.count_[i]
  }
  self.excess_probability_[0] = 1.0
  self.cumulative_excess_probability_[0] = 0.0
  for i = 0; i < self.size_; i = i + 1 {
    if total_count > 0 {
      self.density_[i] = 1.0 /
        self.dx_[i] *
        self.count_[i].to_double() /
        total_count.to_double()
      if self.count_[i] > 0 {
        self.average_[i] = self.average_[i] / self.count_[i].to_double()
      }
    }
    if self.density_[i] == 0.0 {
      self.average_[i] = self.x_[i] + self.dx_[i] / 2.0
    }
    self.cumulative_density_[i] = self.density_[i] * self.dx_[i]
    if i > 0 {
      self.cumulative_density_[i] = self.cumulative_density_[i] +
        self.cumulative_density_[i - 1]
      self.excess_probability_[i] = 1.0 - self.cumulative_density_[i - 1]
      self.cumulative_excess_probability_[i] = self.excess_probability_[i - 1] *
        self.dx_[i - 1] +
        self.cumulative_excess_probability_[i - 1]
    }
  }
  self.is_normalized_ = true
}

///|
pub fn Distribution::density(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  self.normalize()
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.density_[bucket]
}

///|
pub fn Distribution::cumulative(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  self.normalize()
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.cumulative_density_[bucket]
}

///|
pub fn Distribution::excess(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  self.normalize()
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.excess_probability_[bucket]
}

///|
pub fn Distribution::cumulative_excess(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  self.normalize()
  @base.ql_require(
    bucket >= 0 && bucket < self.cumulative_excess_probability_.length(),
    "bucket out of range",
  )
  self.cumulative_excess_probability_[bucket]
}

///|
pub fn Distribution::average(
  self : Distribution,
  bucket : Int32,
) -> Double raise @base.QlError {
  @base.ql_require(bucket >= 0 && bucket < self.size_, "bucket out of range")
  self.average_[bucket]
}

///|
pub fn Distribution::confidence_level(
  self : Distribution,
  quantile : Double,
) -> Double raise @base.QlError {
  self.normalize()
  for i = 0; i < self.size_; i = i + 1 {
    if self.cumulative_density_[i] > quantile {
      return self.x_[i] + self.dx_[i]
    }
  }
  self.x_[self.size_ - 1] + self.dx_[self.size_ - 1]
}

///|
pub fn Distribution::expected_value(self : Distribution) -> Double {
  self.normalize()
  let mut expected = 0.0
  for i = 0; i < self.size_; i = i + 1 {
    let midpoint = self.x_[i] + self.dx_[i] / 2.0
    expected = expected + midpoint * self.dx_[i] * self.density_[i]
  }
  expected
}

///|
/// Expected payoff evaluated at each bucket midpoint.
pub fn Distribution::expected_value_with(
  self : Distribution,
  payoff : (Double) -> Double raise,
) -> Double raise {
  self.normalize()
  let mut expected = 0.0
  for i = 0; i < self.size_; i = i + 1 {
    let midpoint = self.x_[i] + self.dx_[i] / 2.0
    expected = expected + payoff(midpoint) * self.dx_[i] * self.density_[i]
  }
  expected
}

///|
pub fn Distribution::tranche_expected_value(
  self : Distribution,
  attachment : Double,
  detachment : Double,
) -> Double raise @base.QlError {
  self.normalize()
  let mut expected = 0.0
  for i = 0; i < self.size_; i = i + 1 {
    let midpoint = self.x_[i] + self.dx_[i] / 2.0
    if midpoint < attachment {
      continue
    }
    if midpoint > detachment {
      break
    }
    expected = expected +
      (midpoint - attachment) * self.dx_[i] * self.density_[i]
  }
  expected +
  (detachment - attachment) * (1.0 - self.cumulative_density(detachment))
}

///|
pub fn Distribution::cumulative_excess_probability(
  self : Distribution,
  start : Double,
  end : Double,
) -> Double raise @base.QlError {
  self.normalize()
  @base.ql_require(end <= self.xmax_, "end of interval out of range")
  @base.ql_require(start >= self.xmin_, "start of interval out of range")
  let i = self.locate(start)
  let j = self.locate(end)
  self.cumulative_excess_probability_[j] -
  self.cumulative_excess_probability_[i]
}

///|
pub fn Distribution::cumulative_density(
  self : Distribution,
  coordinate : Double,
) -> Double raise @base.QlError {
  @base.ql_require(self.size_ > 0, "distribution is empty")
  let tiny = self.dx_[self.size_ - 1] * 1.0e-3
  @base.ql_require(coordinate > 0.0, "x must be positive")
  self.normalize()
  for i = 0; i < self.size_; i = i + 1 {
    if self.x_[i] + self.dx_[i] + tiny >= coordinate {
      let lower_cumulative = if i == 0 {
        0.0
      } else {
        self.cumulative_density_[i - 1]
      }
      return (
          (coordinate - self.x_[i]) * self.cumulative_density_[i] +
          (self.x_[i] + self.dx_[i] - coordinate) * lower_cumulative
        ) /
        self.dx_[i]
    }
  }
  @base.ql_fail("x beyond distribution cutoff")
}

///|
/// Transform this distribution into the tranche loss distribution.
pub fn Distribution::tranche(
  self : Distribution,
  attachment : Double,
  detachment : Double,
) -> Unit raise @base.QlError {
  @base.ql_require(attachment < detachment, "attachment >= detachment point")
  @base.ql_require(
    self.size_ > 0 &&
    self.x_[self.size_ - 1] > attachment &&
    self.x_[self.size_ - 1] + self.dx_[self.size_ - 1] >= detachment,
    "attachment or detachment too large",
  )
  self.normalize()
  while self.x_[0] < attachment {
    ignore(self.x_.remove(0))
    ignore(self.dx_.remove(0))
    ignore(self.count_.remove(0))
    ignore(self.density_.remove(0))
    ignore(self.cumulative_density_.remove(0))
    ignore(self.excess_probability_.remove(0))
  }
  let mut detach_index = -1
  for i = 0; i < self.x_.length(); i = i + 1 {
    if detach_index < 0 && self.x_[i] > detachment {
      detach_index = i
    }
  }
  if detach_index >= 0 {
    while self.x_.length() > detach_index + 1 {
      ignore(self.x_.pop())
    }
  }
  self.size_ = self.x_.length()
  while self.cumulative_density_.length() > self.size_ {
    ignore(self.cumulative_density_.pop())
  }
  self.cumulative_density_[self.size_ - 1] = 1.0
  while self.count_.length() > self.size_ {
    ignore(self.count_.pop())
  }
  while self.dx_.length() > self.size_ {
    ignore(self.dx_.pop())
  }
  for i = 0; i < self.size_; i = i + 1 {
    let shifted = self.x_[i] - attachment
    self.x_[i] = if shifted < 0.0 {
      0.0
    } else if shifted > detachment - attachment {
      detachment - attachment
    } else {
      shifted
    }
  }
  self.density_ = []
  self.excess_probability_ = []
  self.cumulative_excess_probability_ = []
  self.density_.push(self.cumulative_density_[0] / self.dx_[0])
  self.excess_probability_.push(1.0)
  for i = 1; i < self.size_ - 1; i = i + 1 {
    self.excess_probability_.push(1.0 - self.cumulative_density_[i - 1])
    self.density_.push(
      (self.cumulative_density_[i] - self.cumulative_density_[i - 1]) /
      self.dx_[i],
    )
  }
  self.excess_probability_.push(1.0 - self.cumulative_density_[self.size_ - 1])
  self.density_.push(
    (1.0 - self.cumulative_density_[self.size_ - 1]) / self.dx_[self.size_ - 1],
  )
}

///|
/// Distribution operations that need access to private distribution state.
pub struct ManipulateDistribution {}

///|
pub fn ManipulateDistribution::convolve(
  first : Distribution,
  second : Distribution,
) -> Distribution raise @base.QlError {
  @base.ql_require(first.size_ > 0 && second.size_ > 0, "distribution is empty")
  @base.ql_require(
    first.dx_[0] == second.dx_[0],
    "bucket sizes differ in d1 and d2",
  )
  for i = 1; i < first.size_; i = i + 1 {
    @base.ql_require(
      first.dx_[i] == first.dx_[i - 1],
      "bucket size varies in d1",
    )
  }
  for i = 1; i < second.size_; i = i + 1 {
    @base.ql_require(
      second.dx_[i] == second.dx_[i - 1],
      "bucket size varies in d2",
    )
  }
  @base.ql_require(
    first.xmin_ == 0.0 && second.xmin_ == 0.0,
    "distributions offset larger than 0",
  )
  let result = Distribution::new(
    size=first.size_ + second.size_ - 1,
    xmin=0.0,
    xmax=first.xmax_ + second.xmax_,
  )
  for i = 0; i < result.size_; i = i + 1 {
    result.excess_probability_[i] = 0.0
  }
  for i1 = 0; i1 < first.size_; i1 = i1 + 1 {
    let width = first.dx_[i1]
    for i2 = 0; i2 < second.size_; i2 = i2 + 1 {
      let index = i1 + i2
      result.density_[index] = first.density_[i1] * second.density_[i2] * width
    }
  }
  result.excess_probability_[0] = 1.0
  for i = 0; i < result.size_; i = i + 1 {
    result.cumulative_density_[i] = result.density_[i] * result.dx_[i]
    if i > 0 {
      result.cumulative_density_[i] = result.cumulative_density_[i] +
        result.cumulative_density_[i - 1]
      result.excess_probability_[i] = result.excess_probability_[i - 1] -
        result.density_[i - 1] * result.dx_[i - 1]
    }
  }
  result
}

///|
pub fn Distribution::expected_shortfall(
  self : Distribution,
  percentile : Double,
) -> Double raise @base.QlError {
  @base.ql_require(
    percentile >= 0.0 && percentile <= 1.0,
    "incorrect percentile",
  )
  self.normalize()
  let index = self.locate(self.confidence_level(percentile))
  if index == self.size_ - 1 {
    return self.x_[self.size_ - 1]
  }
  let mut expected = 0.0
  for i = index; i < self.size_; i = i + 1 {
    let previous_cumulative = if i == 0 {
      0.0
    } else {
      self.cumulative_density_[i - 1]
    }
    expected = expected +
      self.x_[i] * (self.cumulative_density_[i] - previous_cumulative)
  }
  expected / (1.0 - self.cumulative_density_[index])
}
