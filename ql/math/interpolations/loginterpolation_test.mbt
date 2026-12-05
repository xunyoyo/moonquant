// Ported from QuantLib v1.44 ql/math/interpolations/loginterpolation.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003, 2008, 2009 Ferdinando Ametrano
// Copyright (C) 2004, 2007, 2008 StatPro Italia srl

///|
fn assert_log_factory_endpoints(
  first : @interpolations.Interpolation,
  second : @interpolations.Interpolation,
) -> Unit raise {
  assert_true(@math.close(first.call(2.0), 4.0))
  assert_true(@math.close(second.call(2.0), 9.0))
}

///|
test "log cubic convenience factories interpolate independent data sets" {
  let x = [0.0, 1.0, 2.0]
  let first_y = [1.0, 2.0, 4.0]
  let second_y = [1.0, 3.0, 9.0]

  let kruger = @interpolations.KrugerLog::new()
  assert_log_factory_endpoints(
    kruger.interpolate(x, first_y),
    kruger.interpolate(x, second_y),
  )

  let monotonic = @interpolations.MonotonicLogCubic::new()
  assert_log_factory_endpoints(
    monotonic.interpolate(x, first_y),
    monotonic.interpolate(x, second_y),
  )

  let default_factory = @interpolations.DefaultLogCubic::new()
  assert_log_factory_endpoints(
    default_factory.interpolate(x, first_y),
    default_factory.interpolate(x, second_y),
  )
}

///|
test "log mixed cubic convenience factories interpolate independent data sets" {
  let x = [0.0, 1.0, 2.0]
  let first_y = [1.0, 2.0, 4.0]
  let second_y = [1.0, 3.0, 9.0]

  let kruger = @interpolations.KrugerLogMixedLinearCubic::new(1)
  assert_log_factory_endpoints(
    kruger.interpolate(x, first_y),
    kruger.interpolate(x, second_y),
  )

  let monotonic = @interpolations.MonotonicLogMixedLinearCubic::new(1)
  assert_log_factory_endpoints(
    monotonic.interpolate(x, first_y),
    monotonic.interpolate(x, second_y),
  )

  let default_factory = @interpolations.DefaultLogMixedLinearCubic::new(1)
  assert_log_factory_endpoints(
    default_factory.interpolate(x, first_y),
    default_factory.interpolate(x, second_y),
  )
}
