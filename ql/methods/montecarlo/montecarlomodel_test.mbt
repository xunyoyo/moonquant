///|
test "monte carlo model accumulates scalar results" {
  let source = McPathSource::new(
    next=() => @randomnumbers.Sample::new(3.0, 1.0),
    antithetic=() => @randomnumbers.Sample::new(3.0, 1.0),
  )
  let model = MonteCarloModel::with_general_statistics(
    source,
    value => value * 2.0,
    false,
  )
  model.addSamples(2)
  assert_eq(model.sampleAccumulator().samples(), 2)
  assert_eq(model.sampleAccumulator().mean(), 6.0)
}

///|
test "monte carlo model accumulates multipath array results" {
  let source = McPathSource::new(
    next=() => @randomnumbers.Sample::new(MultiPath::empty(), 1.0),
    antithetic=() => @randomnumbers.Sample::new(MultiPath::empty(), 1.0),
  )
  let model = MonteCarloModel::with_sequence_statistics(
    source,
    _ => @linear_algebra.QlArray::from_iter([2.0, 4.0].iter()),
    false,
  )
  model.addSamples(1)
  let stats = model.sampleAccumulator()
  assert_eq(stats.size(), 2)
  assert_eq(stats.mean()[0], 2.0)
  assert_eq(stats.mean()[1], 4.0)
}

///|
test "monte carlo model averages antithetic results" {
  let source = McPathSource::new(
    next=() => @randomnumbers.Sample::new(2.0, 1.0),
    antithetic=() => @randomnumbers.Sample::new(4.0, 1.0),
  )
  let model = MonteCarloModel::with_general_statistics(
    source,
    value => value,
    true,
  )
  model.addSamples(1)
  assert_eq(model.sampleAccumulator().mean(), 3.0)
}

///|
test "monte carlo model applies a control variate" {
  let source = McPathSource::new(
    next=() => @randomnumbers.Sample::new(5.0, 1.0),
    antithetic=() => @randomnumbers.Sample::new(5.0, 1.0),
  )
  let control_source = McPathSource::new(
    next=() => @randomnumbers.Sample::new(2.0, 1.0),
    antithetic=() => @randomnumbers.Sample::new(2.0, 1.0),
  )
  let model = MonteCarloModel::with_general_statistics(
    source,
    value => value,
    false,
    control_pricer=value => value,
    control_option_value=10.0,
    control_path_source=control_source,
  )
  model.addSamples(1)
  assert_eq(model.sampleAccumulator().mean(), 13.0)
}

///|
fn reused_buffer_source() -> McPathSource[MultiPath] {
  McPathSource::new(
    next=() => @randomnumbers.Sample::new(MultiPath::empty(), 1.0),
    antithetic=() => @randomnumbers.Sample::new(MultiPath::empty(), 1.0),
  )
}

///|
fn write_reused_result(
  buffer : @linear_algebra.QlArray,
  first : Double,
  second : Double,
) -> @linear_algebra.QlArray {
  buffer[0] = first
  buffer[1] = second
  buffer
}

///|
test "monte carlo model snapshots reused buffers before antithetic averaging" {
  let mut price_call = 0
  let buffer = @linear_algebra.QlArray::new(2)
  let model = MonteCarloModel::with_sequence_statistics(
    reused_buffer_source(),
    _ => {
      price_call += 1
      if price_call == 1 {
        write_reused_result(buffer, 2.0, 4.0)
      } else {
        write_reused_result(buffer, 4.0, 8.0)
      }
    },
    true,
  )
  model.addSamples(1)
  let mean = model.sampleAccumulator().mean()
  assert_eq(mean[0], 3.0)
  assert_eq(mean[1], 6.0)
}

///|
test "monte carlo model snapshots regular price before same-source control pricing" {
  let buffer = @linear_algebra.QlArray::new(2)
  let model = MonteCarloModel::with_sequence_statistics(
    reused_buffer_source(),
    _ => write_reused_result(buffer, 2.0, 4.0),
    false,
    control_pricer=_ => write_reused_result(buffer, 1.0, 2.0),
    control_option_value=@linear_algebra.QlArray::from_iter([3.0, 6.0].iter()),
  )
  model.addSamples(1)
  let mean = model.sampleAccumulator().mean()
  assert_eq(mean[0], 4.0)
  assert_eq(mean[1], 8.0)
}

///|
test "monte carlo model snapshots regular price before independent control pricing" {
  let buffer = @linear_algebra.QlArray::new(2)
  let model = MonteCarloModel::with_sequence_statistics(
    reused_buffer_source(),
    _ => write_reused_result(buffer, 2.0, 4.0),
    false,
    control_pricer=_ => write_reused_result(buffer, 1.0, 2.0),
    control_option_value=@linear_algebra.QlArray::from_iter([3.0, 6.0].iter()),
    control_path_source=reused_buffer_source(),
  )
  model.addSamples(1)
  let mean = model.sampleAccumulator().mean()
  assert_eq(mean[0], 4.0)
  assert_eq(mean[1], 8.0)
}

///|
test "monte carlo model snapshots antithetic prices before shared control pricing" {
  let mut price_call = 0
  let mut control_call = 0
  let buffer = @linear_algebra.QlArray::new(2)
  let model = MonteCarloModel::with_sequence_statistics(
    reused_buffer_source(),
    _ => {
      price_call += 1
      if price_call == 1 {
        write_reused_result(buffer, 2.0, 4.0)
      } else {
        write_reused_result(buffer, 4.0, 8.0)
      }
    },
    true,
    control_pricer=_ => {
      control_call += 1
      if control_call == 1 {
        write_reused_result(buffer, 1.0, 2.0)
      } else {
        write_reused_result(buffer, 2.0, 4.0)
      }
    },
    control_option_value=@linear_algebra.QlArray::from_iter([3.0, 6.0].iter()),
  )
  model.addSamples(1)
  let mean = model.sampleAccumulator().mean()
  assert_eq(mean[0], 4.5)
  assert_eq(mean[1], 9.0)
}

///|
test "injected accumulator model snapshots antithetic control results" {
  let mut price_call = 0
  let mut control_call = 0
  let buffer = @linear_algebra.QlArray::new(2)
  let stats : @statistics.SequenceStatistics = @statistics.GenericSequenceStatistics::new()
  let model = MonteCarloModel::new(
    reused_buffer_source(),
    _ => {
      price_call += 1
      if price_call == 1 {
        write_reused_result(buffer, 2.0, 4.0)
      } else {
        write_reused_result(buffer, 4.0, 8.0)
      }
    },
    stats,
    fn(stats, value, weight) raise {
      @statistics.GenericSequenceStatistics::add_from_iter(
        stats,
        value.iter(),
        weight~,
      )
    },
    true,
    control_pricer=_ => {
      control_call += 1
      if control_call == 1 {
        write_reused_result(buffer, 1.0, 2.0)
      } else {
        write_reused_result(buffer, 2.0, 4.0)
      }
    },
    control_option_value=@linear_algebra.QlArray::from_iter([3.0, 6.0].iter()),
    control_path_source=reused_buffer_source(),
  )
  model.addSamples(1)
  let mean = model.sampleAccumulator().mean()
  assert_eq(mean[0], 4.5)
  assert_eq(mean[1], 9.0)
}
