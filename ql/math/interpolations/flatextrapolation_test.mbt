// Ported from QuantLib v1.44 ql/math/interpolations/flatextrapolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2026 Junjie Guo

///|
test "flat extrapolation integrates and differentiates the constant tails" {
  let y = [2.0, 4.0]
  let linear = @interpolations.LinearInterpolation::new(
    [1.0, 2.0],
    y,
    update=false,
  )
  let flat = @interpolations.FlatExtrapolator::new(linear)
  let denied = Ok(flat.call(0.0)) catch { error => Err(error) }
  assert_true(denied is Err(@base.QlError::Requirement(_)))
  flat.enable_extrapolation()
  assert_eq(flat.call(0.0), 2.0)
  assert_eq(flat.call(3.0), 4.0)
  assert_eq(flat.primitive(0.0), -2.0)
  assert_eq(flat.primitive(3.0), 7.0)
  assert_eq(flat.derivative(0.0), 0.0)
  assert_eq(flat.derivative(1.0), 2.0)
  assert_eq(flat.second_derivative(3.0), 0.0)
  y[1] = 5.0
  flat.update()
  assert_eq(flat.call(3.0), 5.0)
}

///|
priv suberror KernelEvaluationError {
  KernelEvaluationError
}

///|
test "flat extrapolation propagates kernel callback errors" {
  let mut fail_kernel = false
  let kernel = @interpolations.KernelInterpolation::new(
    [1.0, 2.0],
    [2.0, 4.0],
    distance => {
      if fail_kernel {
        raise KernelEvaluationError
      }
      if distance == 0.0 {
        1.0
      } else {
        0.0
      }
    },
  )
  let flat = @interpolations.FlatExtrapolator::new(kernel)
  assert_eq(flat.call(0.0, allow_extrapolation=true), 2.0)
  fail_kernel = true
  let result = Ok(flat.call(0.0, allow_extrapolation=true)) catch {
    error => Err(error)
  }
  assert_true(result is Err(KernelEvaluationError))
}
