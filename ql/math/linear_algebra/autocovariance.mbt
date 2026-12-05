// Ported from QuantLib v1.44 ql/math/autocovariance.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2010 Liquidnet Holdings, Inc.

///|
fn double_ft_impl(
  data : QlArray,
) -> Array[@complex.Complex] raise @base.QlError {
  let order = @ql_math.FastFourierTransform::min_order(data.length()) + 1
  let fft = @ql_math.FastFourierTransform::new(order)
  let transformed = Array::make(fft.output_size(), @complex.Complex::new(0.0))
  fft.transform(data.data[:], transformed)
  let power = QlArray::new(transformed.length())
  for i, z in transformed {
    power.set(i, z.real() * z.real() + z.imag() * z.imag())
    transformed[i] = @complex.Complex::new(0.0)
  }
  fft.transform(power.data[:], transformed)
  transformed
}

///|
fn remove_mean_impl(data : QlArray) -> Double {
  let mean = for i, value in data.iter(); mean = 0.0 {
    continue (mean * i.to_double() + value) / (i + 1).to_double()
  } nobreak {
    mean
  }
  for i in 0..<data.length() {
    data.set(i, data[i] - mean)
  }
  mean
}

///|
pub fn convolutions(
  data : QlArray,
  max_lag : Int32,
) -> QlArray raise @base.QlError {
  @base.ql_require(
    max_lag >= 0 && max_lag < data.length(),
    "maxLag must be less than data size",
  )
  let transformed = double_ft_impl(data)
  let scale = 1.0 / transformed.length().to_double()
  QlArray::from_buffer(
    FixedArray::makei(max_lag + 1, i => transformed[i].real() * scale),
  )
}

///|
pub fn autocovariances(
  data : QlArray,
  max_lag : Int32,
  reuse~ : Bool = false,
) -> QlArray raise @base.QlError {
  let input = if reuse { data } else { data.copy() }
  if reuse {
    ignore(remove_mean_impl(input))
  }
  autocovariances_centered(input, max_lag)
}

///|
fn autocovariances_centered(
  data : QlArray,
  max_lag : Int32,
) -> QlArray raise @base.QlError {
  @base.ql_require(
    max_lag >= 0 && max_lag < data.length(),
    "number of covariances must be less than data size",
  )
  let transformed = double_ft_impl(data)
  let scale = 1.0 / transformed.length().to_double()
  QlArray::from_buffer(
    FixedArray::makei(max_lag + 1, i => {
      transformed[i].real() * scale / (data.length() - i).to_double()
    }),
  )
}

///|
pub fn autocovariances_with_mean(
  data : QlArray,
  max_lag : Int32,
  reuse~ : Bool = false,
) -> (Double, QlArray) raise @base.QlError {
  let input = if reuse { data } else { data.copy() }
  let mean = remove_mean_impl(input)
  (mean, autocovariances_centered(input, max_lag))
}

///|
pub fn autocorrelations(
  data : QlArray,
  max_lag : Int32,
  reuse~ : Bool = false,
) -> QlArray raise @base.QlError {
  let input = if reuse { data } else { data.copy() }
  if reuse {
    ignore(remove_mean_impl(input))
  }
  autocorrelations_centered(input, max_lag)
}

///|
fn autocorrelations_centered(
  data : QlArray,
  max_lag : Int32,
) -> QlArray raise @base.QlError {
  @base.ql_require(
    max_lag >= 0 && max_lag < data.length(),
    "number of correlations must be less than data size",
  )
  let transformed = double_ft_impl(data)
  let scale = 1.0 / transformed.length().to_double()
  let n = data.length().to_double()
  let variance = transformed[0].real() * scale / n
  QlArray::from_buffer(
    FixedArray::makei(max_lag + 1, i => {
      if i == 0 {
        variance * n / (n - 1.0)
      } else {
        transformed[i].real() * scale / (variance * (n - i.to_double()))
      }
    }),
  )
}

///|
pub fn autocorrelations_with_mean(
  data : QlArray,
  max_lag : Int32,
  reuse~ : Bool = false,
) -> (Double, QlArray) raise @base.QlError {
  let input = if reuse { data } else { data.copy() }
  let mean = remove_mean_impl(input)
  (mean, autocorrelations_centered(input, max_lag))
}
