// Ported from QuantLib v1.44 ql/math/interpolations/kernelinterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Dimitri Reiswich

///|
test "kernel retains the QR solution after residual validation fails" {
  let y = [1.0, 1.0, 1.0, 1.0]
  let kernel = @interpolations.KernelInterpolation::new(
    [0.0, 0.125, 0.25, 0.375],
    y,
    distance => if distance <= 0.5 { 1.0 } else { 0.0 },
  )
  assert_true((kernel.call(0.0) - 1.0).abs() < 1.0e-12)
  y[0] = 5.0
  let result = Ok(kernel.update()) catch { error => Err(error) }
  assert_true(
    result
    is Err(
      @base.QlError::Requirement("Inversion failed in 1d kernel interpolation"),
    ),
  )
  assert_true((kernel.call(0.0) - 2.0).abs() < 1.0e-12)
}
