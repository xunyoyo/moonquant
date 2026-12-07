// Ported from QuantLib v1.44 ql/pricingengines/vanilla/discretizedvanillaoption.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/vanilla/discretizedvanillaoption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2004, 2007 StatPro Italia srl

///|
/// Vanilla option state on a lattice.
pub struct DiscretizedVanillaOption {
  priv base : @lattice.DiscretizedAssetBase
  priv payoff : &@valuation.Payoff
  priv exercise_type : @valuation.ExerciseType
  priv stopping_times : Array[@base.Time]
}

///|
/// Builds exercise stopping times from the option's exercise dates. A supplied
/// time grid snaps each date to its closest node, matching QuantLib's constructor.
pub fn DiscretizedVanillaOption::new(
  arguments : @valuation.OptionArguments,
  process : &@processes.StochasticProcess,
  grid? : @lattice.TimeGrid,
) -> DiscretizedVanillaOption raise @base.QlError {
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("vanilla option arguments have no exercise")
  }
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("vanilla option arguments have no payoff")
  }
  let dates = exercise.dates()
  let stopping_times = Array::make(dates.length(), 0.0)
  let time_grid = match grid {
    Some(grid) => grid
    None => @lattice.TimeGrid::default()
  }
  for i in 0..<dates.length() {
    let time = process.time(dates[i])
    stopping_times[i] = if time_grid.empty() {
      time
    } else {
      time_grid.closest_time(time)
    }
  }
  {
    base: @lattice.DiscretizedAssetBase::new(),
    payoff,
    exercise_type: exercise.type_(),
    stopping_times,
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedVanillaOption with fn base(
  self,
) {
  self.base
}

///|
/// Resets values and applies the option's exercise condition.
pub fn DiscretizedVanillaOption::reset(
  self : DiscretizedVanillaOption,
  size : @base.Size,
) -> Unit raise {
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=0.0),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
/// Reset the lattice values to zero and apply any exercise condition at the
/// asset's current time.
pub impl @lattice.DiscretizedAsset for DiscretizedVanillaOption with fn reset(
  self,
  size,
) raise {
  DiscretizedVanillaOption::reset(self, size)
}

///|
/// Returns the stopping times collected for the option.
pub fn DiscretizedVanillaOption::mandatory_times(
  self : DiscretizedVanillaOption,
) -> Array[@base.Time] {
  self.stopping_times.copy()
}

///|
/// Returns the option's exercise times. Corresponds to `mandatoryTimes()`.
pub impl @lattice.DiscretizedAsset for DiscretizedVanillaOption with fn mandatory_times(
  self,
) {
  DiscretizedVanillaOption::mandatory_times(self)
}

///|
/// This adjustment hook is protected in C++ and runs after other post-adjustments.
pub impl @lattice.DiscretizedAsset for DiscretizedVanillaOption with fn post_adjust_values_impl(
  self,
) raise {
  let now = @lattice.DiscretizedAsset::time(self)
  match self.exercise_type {
    American => {
      @base.ql_require(
        self.stopping_times.length() >= 2,
        "American exercise requires two stopping times",
      )
      if now <= self.stopping_times[1] && now >= self.stopping_times[0] {
        self.apply_specific_condition()
      }
    }
    European => {
      @base.ql_require(
        !self.stopping_times.is_empty(),
        "European exercise requires a stopping time",
      )
      if self.base.is_on_time(self.stopping_times[0]) {
        self.apply_specific_condition()
      }
    }
    Bermudan =>
      for stopping_time in self.stopping_times {
        if self.base.is_on_time(stopping_time) {
          self.apply_specific_condition()
        }
      }
  }
}

///|
fn DiscretizedVanillaOption::apply_specific_condition(
  self : DiscretizedVanillaOption,
) -> Unit raise {
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  let time = @lattice.DiscretizedAsset::time(self)
  let grid = @lattice.Lattice::grid(lattice, time)
  let values = @lattice.DiscretizedAsset::values_mut(self)
  for j in 0..<values.length() {
    let payoff_value = self.payoff.evaluate(grid[j])
    if values[j] < payoff_value {
      values[j] = payoff_value
    }
  }
}
