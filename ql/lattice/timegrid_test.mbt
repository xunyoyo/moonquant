// Ported from QuantLib v1.44 test-suite/timegrid.cpp.

///|
test "timegrid.cpp::testConstructorAdditionalSteps" {
  let grid = @lattice.TimeGrid::from_iter_with_steps([1.0, 2.0, 4.0].iter(), 8) catch {
    _ => abort("construction failed")
  }
  let expected = [0.0, 0.5, 1.0, 1.5, 2.0, 2.5, 3.0, 3.5, 4.0]
  assert_eq(grid.iter().to_array(), expected)
}

///|
test "timegrid.cpp::testConstructorMandatorySteps" {
  let grid = @lattice.TimeGrid::from_iter([0.0, 1.0, 2.0, 4.0].iter()) catch {
    _ => abort("construction failed")
  }
  let expected = [0.0, 1.0, 2.0, 4.0]
  assert_eq(grid.iter().to_array(), expected)
}

///|
test "timegrid.cpp::testConstructorAdditionalStepsAutomatically" {
  let grid = @lattice.TimeGrid::from_iter_with_steps(
    [0.0, 1.0, 2.0, 4.0].iter(),
    0,
  ) catch {
    _ => abort("construction failed")
  }
  let expected = [0.0, 1.0, 2.0, 3.0, 4.0]
  assert_eq(grid.iter().to_array(), expected)
}

///|
test "timegrid.cpp::testConstructorEvenSteps" {
  let end_time = 10.0
  let steps = 5
  let grid = @lattice.TimeGrid::new(end_time, steps) catch {
    _ => abort("construction failed")
  }
  let expected = [0.0, 2.0, 4.0, 6.0, 8.0, 10.0]
  assert_eq(grid.iter().to_array(), expected)
}

///|
test "timegrid.cpp::testConstructorEmptyIterator" {
  let result : Result[@lattice.TimeGrid, @base.QlError] = Ok(
    @lattice.TimeGrid::from_iter([].iter()),
  ) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Requirement("empty time sequence")))
}

///|
test "timegrid.cpp::testConstructorNegativeValuesInIterator" {
  let result : Result[@lattice.TimeGrid, @base.QlError] = Ok(
    @lattice.TimeGrid::from_iter([-3.0, 1.0, 4.0, 5.0].iter()),
  ) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Requirement("negative times not allowed")),
  )
}

///|
test "timegrid.cpp::testIndex" {
  let grid = @lattice.TimeGrid::from_iter([1.0, 2.0, 5.0].iter()) catch {
    _ => abort("construction failed")
  }
  let early_outside : Result[Int32, @base.QlError] = Ok(grid.index(-2.0)) catch {
    error => Err(error)
  }
  assert_true(early_outside is Err(_))
  assert_eq(grid.size(), 4)
  let early_inside : Result[Int32, @base.QlError] = Ok(grid.index(-0.1)) catch {
    error => Err(error)
  }
  assert_true(early_inside is Err(_))
  assert_eq(grid.index(0.0), 0)
  let between_zero_and_one : Result[Int32, @base.QlError] = Ok(grid.index(0.5)) catch {
    error => Err(error)
  }
  assert_true(between_zero_and_one is Err(_))
  assert_eq(grid.index(1.0), 1)
  let between_one_and_two : Result[Int32, @base.QlError] = Ok(grid.index(1.1)) catch {
    error => Err(error)
  }
  assert_true(between_one_and_two is Err(_))
  assert_eq(grid.index(2.0), 2)
  let between_two_and_five : Result[Int32, @base.QlError] = Ok(grid.index(2.9)) catch {
    error => Err(error)
  }
  assert_true(between_two_and_five is Err(_))
  assert_eq(grid.index(5.0), 3)
  let after_end : Result[Int32, @base.QlError] = Ok(grid.index(5.1)) catch {
    error => Err(error)
  }
  assert_true(after_end is Err(_))
}

///|
test "timegrid.cpp::testClosestIndex" {
  let grid = @lattice.TimeGrid::from_iter([1.0, 2.0, 5.0].iter()) catch {
    _ => abort("construction failed")
  }
  let expected_index = 3
  assert_eq(grid.closest_index(4.0), expected_index)
}

///|
test "timegrid.cpp::testClosestTime" {
  let grid = @lattice.TimeGrid::from_iter([1.0, 2.0, 5.0].iter()) catch {
    _ => abort("construction failed")
  }
  let expected_time = 5.0
  assert_eq(grid.closest_time(4.0), expected_time)
}

///|
test "timegrid.cpp::testMandatoryTimes" {
  let input = [1.0, 2.0, 4.0]
  let grid = @lattice.TimeGrid::from_iter_with_steps(input.iter(), 8) catch {
    _ => abort("construction failed")
  }
  let expected = input
  assert_eq(grid.mandatory_times(), expected)
}

///|
test "TimeGrid::at raises a catchable error for an out-of-range index" {
  let grid = @lattice.TimeGrid::from_iter([0.0, 1.0].iter()) catch {
    _ => abort("construction failed")
  }
  let result : Result[Double, @base.QlError] = Ok(grid.at(2)) catch {
    error => Err(error)
  }
  assert_true(
    result is Err(@base.QlError::Failure("time grid index out of range")),
  )
  assert_eq(grid.at(1), 1.0)
}
