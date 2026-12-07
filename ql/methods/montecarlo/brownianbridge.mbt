// Ported from QuantLib v1.44 ql/methods/montecarlo/brownianbridge.hpp.
// Ported from QuantLib v1.44 ql/methods/montecarlo/brownianbridge.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 Ferdinando Ametrano
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2009 Bojan Nikolic
// Copyright (C) 2002 Peter Jäckel

///|
/// Constructs normalized Brownian-bridge variations from Gaussian variates.
pub struct BrownianBridge {
  priv size_ : Int32
  priv times_ : Array[Double]
  priv sqrt_dt_ : Array[Double]
  priv bridge_index_ : Array[Int32]
  priv left_index_ : Array[Int32]
  priv right_index_ : Array[Int32]
  priv left_weight_ : Array[Double]
  priv right_weight_ : Array[Double]
  priv std_dev_ : Array[Double]
}

///|
/// Creates a bridge over unit-length time steps.
pub fn BrownianBridge::new(steps : Int32) -> BrownianBridge {
  let times = Array::make(steps, 0.0)
  for i in 0..<steps {
    times[i] = (i + 1).to_double()
  }
  BrownianBridge::initialize(times)
}

///|
/// Creates a bridge using the supplied step times.
pub fn BrownianBridge::with_times(times : Array[Double]) -> BrownianBridge {
  BrownianBridge::initialize(times.copy())
}

///|
/// Creates a bridge from the positive-time points of a time grid.
pub fn BrownianBridge::with_time_grid(
  time_grid : @lattice.TimeGrid,
) -> BrownianBridge {
  let size = time_grid.size() - 1
  let times = Array::make(size, 0.0)
  for i in 0..<size {
    times[i] = time_grid[i + 1]
  }
  BrownianBridge::initialize(times)
}

///|
fn BrownianBridge::initialize(times : Array[Double]) -> BrownianBridge {
  let size = times.length()
  let sqrt_dt = Array::make(size, 0.0)
  for i in 0..<size {
    sqrt_dt[i] = if i == 0 {
      times[0].sqrt()
    } else {
      (times[i] - times[i - 1]).sqrt()
    }
  }
  let bridge_index = Array::make(size, 0)
  let left_index = Array::make(size, 0)
  let right_index = Array::make(size, 0)
  let left_weight = Array::make(size, 0.0)
  let right_weight = Array::make(size, 0.0)
  let std_dev = Array::make(size, 0.0)
  if size > 0 {
    let map = Array::make(size, 0)
    map[size - 1] = 1
    bridge_index[0] = size - 1
    std_dev[0] = times[size - 1].sqrt()
    let mut j = 0
    for i in 1..<size {
      while map[j] != 0 {
        j += 1
      }
      let mut k = j
      while map[k] == 0 {
        k += 1
      }
      let l = j + ((k - 1 - j) >> 1)
      map[l] = i
      bridge_index[i] = l
      left_index[i] = j
      right_index[i] = k
      if j != 0 {
        left_weight[i] = (times[k] - times[l]) / (times[k] - times[j - 1])
        right_weight[i] = (times[l] - times[j - 1]) / (times[k] - times[j - 1])
        std_dev[i] = ((times[l] - times[j - 1]) *
        (times[k] - times[l]) /
        (times[k] - times[j - 1])).sqrt()
      } else {
        left_weight[i] = (times[k] - times[l]) / times[k]
        right_weight[i] = times[l] / times[k]
        std_dev[i] = (times[l] * (times[k] - times[l]) / times[k]).sqrt()
      }
      j = k + 1
      if j >= size {
        j = 0
      }
    }
  }
  {
    size_: size,
    times_: times,
    sqrt_dt_: sqrt_dt,
    bridge_index_: bridge_index,
    left_index_: left_index,
    right_index_: right_index,
    left_weight_: left_weight,
    right_weight_: right_weight,
    std_dev_: std_dev,
  }
}

///|
pub fn BrownianBridge::size(self : BrownianBridge) -> Int32 {
  self.size_
}

///|
pub fn BrownianBridge::times(self : BrownianBridge) -> Array[Double] {
  self.times_.copy()
}

///|
pub fn BrownianBridge::bridge_index(self : BrownianBridge) -> Array[Int32] {
  self.bridge_index_.copy()
}

///|
pub fn BrownianBridge::left_index(self : BrownianBridge) -> Array[Int32] {
  self.left_index_.copy()
}

///|
pub fn BrownianBridge::right_index(self : BrownianBridge) -> Array[Int32] {
  self.right_index_.copy()
}

///|
pub fn BrownianBridge::left_weight(self : BrownianBridge) -> Array[Double] {
  self.left_weight_.copy()
}

///|
pub fn BrownianBridge::right_weight(self : BrownianBridge) -> Array[Double] {
  self.right_weight_.copy()
}

///|
pub fn BrownianBridge::std_deviation(self : BrownianBridge) -> Array[Double] {
  self.std_dev_.copy()
}

///|
/// Transforms Gaussian variates into normalized Brownian-bridge variations.
pub fn BrownianBridge::transform(
  self : BrownianBridge,
  input : ArrayView[Double],
  output : Array[Double],
) -> Unit raise @base.QlError {
  @base.ql_require(input.length() == self.size_, "incompatible sequence size")
  @base.ql_require(output.length() >= self.size_, "incompatible output size")
  if self.size_ == 0 {
    return
  }
  output[self.size_ - 1] = self.std_dev_[0] * input[0]
  for i in 1..<self.size_ {
    let j = self.left_index_[i]
    let k = self.right_index_[i]
    let l = self.bridge_index_[i]
    if j != 0 {
      output[l] = self.left_weight_[i] * output[j - 1] +
        self.right_weight_[i] * output[k] +
        self.std_dev_[i] * input[i]
    } else {
      output[l] = self.right_weight_[i] * output[k] +
        self.std_dev_[i] * input[i]
    }
  }
  for i = self.size_ - 1; i >= 1; i = i - 1 {
    output[i] = (output[i] - output[i - 1]) / self.sqrt_dt_[i]
  }
  output[0] = output[0] / self.sqrt_dt_[0]
}
