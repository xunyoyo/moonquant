// Ported from QuantLib v1.44 ql/experimental/barrieroption/discretizeddoublebarrieroption.hpp.
// Ported from QuantLib v1.44 ql/experimental/barrieroption/discretizeddoublebarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2015 Thema Consulting SA

///|
/// Standard lattice representation of a double-barrier option.
pub struct DiscretizedDoubleBarrierOption {
  priv base : @lattice.DiscretizedAssetBase
  priv arguments : @options.DoubleBarrierOptionArguments
  priv stopping_times : Array[Double]
  priv vanilla : @vanilla.DiscretizedVanillaOption
}

///|
pub fn DiscretizedDoubleBarrierOption::new(
  arguments : @options.DoubleBarrierOptionArguments,
  process : &@processes.StochasticProcess,
  grid? : @lattice.TimeGrid,
) -> Self raise @base.QlError {
  let exercise = match arguments.exercise {
    Some(exercise) => exercise
    None => @base.ql_fail("null exercise given")
  }
  let payoff = match arguments.payoff {
    Some(payoff) => payoff
    None => @base.ql_fail("missing payoff")
  }
  let vanilla = @vanilla.DiscretizedVanillaOption::new(
    @valuation.OptionArguments::new(exercise~, payoff~),
    process,
    grid?,
  )
  let stopping_times = vanilla.mandatory_times()
  @base.ql_require(
    !stopping_times.is_empty(),
    "specify at least one stopping date",
  )
  {
    base: @lattice.DiscretizedAssetBase::new(),
    arguments: copy_double_barrier_arguments(arguments),
    stopping_times,
    vanilla,
  }
}

///|
fn copy_double_barrier_arguments(
  arguments : @options.DoubleBarrierOptionArguments,
) -> @options.DoubleBarrierOptionArguments {
  {
    payoff: arguments.payoff,
    exercise: arguments.exercise,
    barrier_type: arguments.barrier_type,
    barrier_lo: arguments.barrier_lo,
    barrier_hi: arguments.barrier_hi,
    rebate: arguments.rebate,
  }
}

///|
/// Returns a snapshot of the option arguments (K0033).
pub fn DiscretizedDoubleBarrierOption::arguments(
  self : Self,
) -> @options.DoubleBarrierOptionArguments {
  copy_double_barrier_arguments(self.arguments)
}

///|
/// Returns a snapshot of the underlying vanilla option's values (K0033).
pub fn DiscretizedDoubleBarrierOption::vanilla(
  self : Self,
) -> @linear_algebra.QlArray {
  @lattice.DiscretizedAsset::values(self.vanilla)
}

///|
pub fn DiscretizedDoubleBarrierOption::mandatory_times(
  self : Self,
) -> Array[Double] {
  self.stopping_times.copy()
}

///|
pub fn DiscretizedDoubleBarrierOption::reset(
  self : Self,
  size : Int32,
) -> Unit raise {
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  @lattice.DiscretizedAsset::initialize(
    self.vanilla,
    lattice,
    @lattice.DiscretizedAsset::time(self),
  )
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=0.0),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
pub fn DiscretizedDoubleBarrierOption::check_barrier(
  self : Self,
  option_values : @linear_algebra.QlArray,
  grid : @linear_algebra.QlArray,
) -> Unit raise {
  let times = self.stopping_times
  let now = @lattice.DiscretizedAsset::time(self)
  let end_time = self.base.is_on_time(times[times.length() - 1])
  let exercise = self.arguments.exercise.unwrap()
  let stopping_time = match exercise.type_() {
    American => {
      @base.ql_require(
        times.length() >= 2,
        "American exercise requires two stopping times",
      )
      now <= times[1] && now >= times[0]
    }
    European => self.base.is_on_time(times[0])
    Bermudan =>
      for stopping_time in times {
        if self.base.is_on_time(stopping_time) {
          break true
        }
      } nobreak {
        false
      }
  }
  guard self.arguments.barrier_type is Some(barrier_type) else {
    return @base.ql_fail("invalid barrier type")
  }
  let low = self.arguments.barrier_lo.unwrap_or(@base.null())
  let high = self.arguments.barrier_hi.unwrap_or(@base.null())
  let rebate = self.arguments.rebate.unwrap_or(@base.null())
  let payoff = self.arguments.payoff.unwrap()
  let vanilla_values = @lattice.DiscretizedAsset::values_mut(self.vanilla)
  for j in 0..<option_values.length() {
    let spot = grid[j]
    match barrier_type {
      KnockIn =>
        if spot <= low || spot >= high {
          option_values[j] = if stopping_time {
            vanilla_values[j].max(@valuation.Payoff::evaluate(payoff, spot))
          } else {
            vanilla_values[j]
          }
        } else if end_time {
          option_values[j] = rebate
        }
      KnockOut =>
        if spot <= low || spot >= high {
          option_values[j] = rebate
        } else if stopping_time {
          option_values[j] = option_values[j].max(
            @valuation.Payoff::evaluate(payoff, spot),
          )
        }
      KIKO =>
        if spot <= low {
          option_values[j] = if stopping_time {
            vanilla_values[j].max(@valuation.Payoff::evaluate(payoff, spot))
          } else {
            vanilla_values[j]
          }
        } else if spot >= high || end_time {
          option_values[j] = rebate
        }
      KOKI =>
        if spot <= low {
          option_values[j] = rebate
        } else if spot >= high {
          option_values[j] = if stopping_time {
            vanilla_values[j].max(@valuation.Payoff::evaluate(payoff, spot))
          } else {
            vanilla_values[j]
          }
        } else if end_time {
          option_values[j] = rebate
        }
    }
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDoubleBarrierOption with fn base(
  self,
) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDoubleBarrierOption with fn reset(
  self,
  size,
) raise {
  self.reset(size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDoubleBarrierOption with fn mandatory_times(
  self,
) raise {
  self.mandatory_times()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDoubleBarrierOption with fn post_adjust_values_impl(
  self,
) raise {
  let now = @lattice.DiscretizedAsset::time(self)
  if self.arguments.barrier_type != Some(@instruments.KnockOut) {
    @lattice.DiscretizedAsset::rollback(self.vanilla, now)
  }
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  self.check_barrier(
    @lattice.DiscretizedAsset::values_mut(self),
    lattice.grid(now),
  )
}

///|
/// Derman–Kani lattice representation with linear interpolation at barriers.
pub struct DiscretizedDermanKaniDoubleBarrierOption {
  priv base : @lattice.DiscretizedAssetBase
  priv unenhanced : DiscretizedDoubleBarrierOption
}

///|
pub fn DiscretizedDermanKaniDoubleBarrierOption::new(
  arguments : @options.DoubleBarrierOptionArguments,
  process : &@processes.StochasticProcess,
  grid? : @lattice.TimeGrid,
) -> Self raise @base.QlError {
  {
    base: @lattice.DiscretizedAssetBase::new(),
    unenhanced: DiscretizedDoubleBarrierOption::new(arguments, process, grid?),
  }
}

///|
pub fn DiscretizedDermanKaniDoubleBarrierOption::mandatory_times(
  self : Self,
) -> Array[Double] {
  self.unenhanced.mandatory_times()
}

///|
pub fn DiscretizedDermanKaniDoubleBarrierOption::reset(
  self : Self,
  size : Int32,
) -> Unit raise {
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  @lattice.DiscretizedAsset::initialize(
    self.unenhanced,
    lattice,
    @lattice.DiscretizedAsset::time(self),
  )
  @lattice.DiscretizedAsset::set_values(
    self,
    @linear_algebra.QlArray::new(size, fill=0.0),
  )
  @lattice.DiscretizedAsset::adjust_values(self)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniDoubleBarrierOption with fn base(
  self,
) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniDoubleBarrierOption with fn reset(
  self,
  size,
) raise {
  self.reset(size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniDoubleBarrierOption with fn mandatory_times(
  self,
) raise {
  self.mandatory_times()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniDoubleBarrierOption with fn post_adjust_values_impl(
  self,
) raise {
  let now = @lattice.DiscretizedAsset::time(self)
  @lattice.DiscretizedAsset::rollback(self.unenhanced, now)
  let lattice = match @lattice.DiscretizedAsset::method_(self) {
    Some(lattice) => lattice
    None => @base.ql_fail("discretized asset has no lattice method")
  }
  let grid = lattice.grid(now)
  let option_values = @lattice.DiscretizedAsset::values_mut(self)
  self.unenhanced.check_barrier(option_values, grid)
  let arguments = self.unenhanced.arguments
  let barrier_type = arguments.barrier_type.unwrap()
  let low = arguments.barrier_lo.unwrap_or(@base.null())
  let high = arguments.barrier_hi.unwrap_or(@base.null())
  let rebate = arguments.rebate.unwrap_or(@base.null())
  let values = @lattice.DiscretizedAsset::values_mut(self.unenhanced)
  let vanilla = @lattice.DiscretizedAsset::values_mut(self.unenhanced.vanilla)
  match barrier_type {
    KnockIn =>
      for j in 0..<(option_values.length() - 1) {
        if grid[j] <= low && grid[j + 1] > low {
          let lower_to_barrier = low - grid[j]
          let higher_to_barrier = grid[j + 1] - low
          let gap = grid[j + 1] - grid[j]
          option_values[j + 1] = (0.0 : Double).max(
            (
              lower_to_barrier * vanilla[j + 1] +
              higher_to_barrier * values[j + 1]
            ) /
            gap,
          )
        } else if grid[j] < high && grid[j + 1] >= high {
          let lower_to_barrier = high - grid[j]
          let higher_to_barrier = grid[j + 1] - high
          let gap = grid[j + 1] - grid[j]
          option_values[j] = (0.0 : Double).max(
            (lower_to_barrier * values[j] + higher_to_barrier * vanilla[j]) /
            gap,
          )
        }
      }
    KnockOut =>
      for j in 0..<(option_values.length() - 1) {
        if grid[j] <= low && grid[j + 1] > low {
          let a = (low - grid[j]) * rebate
          let b = (grid[j + 1] - low) * values[j + 1]
          option_values[j + 1] = (0.0 : Double).max(
            (a + b) / (grid[j + 1] - grid[j]),
          )
        } else if grid[j] < high && grid[j + 1] >= high {
          let a = (high - grid[j]) * values[j]
          let b = (grid[j + 1] - high) * rebate
          option_values[j] = (0.0 : Double).max(
            (a + b) / (grid[j + 1] - grid[j]),
          )
        }
      }
    KIKO | KOKI => @base.ql_fail("unsupported barrier type")
  }
}
