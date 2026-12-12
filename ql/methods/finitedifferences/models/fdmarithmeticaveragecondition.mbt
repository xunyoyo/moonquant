// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmarithmeticaveragecondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmarithmeticaveragecondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Ralph Schreyer

///|
/// Updates a two-dimensional equity and running-average grid at each fixing.
pub struct FdmArithmeticAverageCondition {
  priv equity : Array[Double]
  priv averages : Array[Double]
  priv average_times : Array[Double]
  priv past_fixings : UInt32
  priv mesher : &@grid.FdmMesher
  priv equity_direction : Int32
}

///|
pub fn FdmArithmeticAverageCondition::new(
  average_times : ArrayView[Double],
  _running_average : Double,
  past_fixings : UInt32,
  mesher : &@grid.FdmMesher,
  equity_direction : Int32,
) -> FdmArithmeticAverageCondition raise @base.QlError {
  let layout = mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(dimensions.length() == 2, "2D allowed only")
  @base.ql_require(
    equity_direction == 0 || equity_direction == 1,
    "equityDirection has to be 0 or 1",
  )
  let average_direction = 1 - equity_direction
  let spacing = layout.spacing()
  let equity_locations = mesher.locations(equity_direction)
  let equity_spacing = spacing[equity_direction]
  let equity = Array::makei(dimensions[equity_direction], i => {
    @math.exp(equity_locations[i * equity_spacing])
  })
  let average_locations = mesher.locations(average_direction)
  let average_spacing = spacing[average_direction]
  let averages = Array::makei(dimensions[average_direction], j => {
    @math.exp(average_locations[j * average_spacing])
  })
  {
    equity,
    averages,
    average_times: average_times.to_owned(),
    past_fixings,
    mesher,
    equity_direction,
  }
}

///|
pub fn FdmArithmeticAverageCondition::apply_to(
  self : FdmArithmeticAverageCondition,
  state : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise @base.QlError {
  let layout = self.mesher.layout()
  @base.ql_require(
    layout.size() == state.length(),
    "inconsistent array dimensions",
  )
  guard self.average_times.search(time) is Some(first_fixing) else { return }
  let mut fixing_count = 0UL
  for fixing_time in self.average_times {
    if fixing_time == time {
      fixing_count += 1
    }
  }
  let before = state.copy()
  // Keep the upstream Size subtraction unsigned before converting to Double.
  let total_fixings = first_fixing.to_uint64() +
    1 +
    self.past_fixings.to_uint64()
  let average_weight = (total_fixings - fixing_count).to_double() /
    total_fixings.to_double()
  let equity_weight = fixing_count.to_double() / total_fixings.to_double()
  let spacing = layout.spacing()
  let equity_spacing = spacing[self.equity_direction]
  let average_spacing = spacing[1 - self.equity_direction]
  for i, equity in self.equity {
    let offset = i * equity_spacing
    let samples = Array::makei(self.averages.length(), j => {
      before[offset + j * average_spacing]
    })
    let interpolation = @interpolations.MonotonicCubicNaturalSpline::new(
      self.averages,
      samples,
    )
    for j, average in self.averages {
      state[offset + j * average_spacing] = interpolation.call(
        average_weight * average + equity_weight * equity,
        allow_extrapolation=true,
      )
    }
  }
}

///|
pub fn FdmArithmeticAverageCondition::as_step_condition(
  self : FdmArithmeticAverageCondition,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) raise {
    self.apply_to(state, time)
  })
}
