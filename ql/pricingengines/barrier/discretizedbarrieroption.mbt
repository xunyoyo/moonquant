// Ported from QuantLib v1.44 ql/pricingengines/barrier/discretizedbarrieroption.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/barrier/discretizedbarrieroption.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2014 Thema Consulting SA

///|
pub struct DiscretizedBarrierOption {
  priv base : @lattice.DiscretizedAssetBase
  priv arguments : @options.BarrierOption
  priv stopping_times : Array[Double]
  priv vanilla : @vanilla_pde_lattice.DiscretizedVanillaOption
}

///|
pub fn DiscretizedBarrierOption::new(
  arguments : @options.BarrierOptionArguments,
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
  let vanilla = @vanilla_pde_lattice.DiscretizedVanillaOption::new(
    @valuation.OptionArguments::new(exercise~, payoff~),
    process,
    grid?,
  )
  let stopping_times = vanilla.mandatory_times()
  @base.ql_require(
    !stopping_times.is_empty(),
    "specify at least one stopping date",
  )
  let barrier_type = match arguments.barrier_type {
    Some(barrier_type) => barrier_type
    None => @base.ql_fail("invalid barrier type")
  }
  let option = @options.BarrierOption::new(
    barrier_type,
    arguments.barrier.unwrap_or(@base.null()),
    arguments.rebate.unwrap_or(@base.null()),
    payoff,
    exercise,
  )
  {
    base: @lattice.DiscretizedAssetBase::new(),
    arguments: option,
    stopping_times,
    vanilla,
  }
}

///|
/// Returns a copy of the vanilla values, corresponding to the C++ const reference (K0033).
pub fn DiscretizedBarrierOption::vanilla(
  self : Self,
) -> @linear_algebra.QlArray {
  @lattice.DiscretizedAsset::values(self.vanilla)
}

///|
/// Returns a copy of the arguments, corresponding to the C++ const reference (K0033).
pub fn DiscretizedBarrierOption::arguments(
  self : Self,
) -> @options.BarrierOptionArguments {
  let arguments = @options.BarrierOptionArguments::new()
  self.arguments.setup_arguments(arguments)
  arguments
}

///|
pub fn DiscretizedBarrierOption::mandatory_times(self : Self) -> Array[Double] {
  self.stopping_times.copy()
}

///|
fn barrier_lattice(
  asset : &@lattice.DiscretizedAsset,
) -> &@lattice.Lattice raise @base.QlError {
  match asset.method_() {
    Some(method_) => method_
    None => @base.ql_fail("discretized asset has no lattice")
  }
}

///|
fn reset_discretized_barrier(
  asset : &@lattice.DiscretizedAsset,
  embedded : &@lattice.DiscretizedAsset,
  size : Int32,
) -> Unit raise {
  embedded.initialize(barrier_lattice(asset), asset.time())
  asset.set_values(@linear_algebra.QlArray::new(size, fill=0.0))
  asset.adjust_values()
}

///|
pub fn DiscretizedBarrierOption::reset(self : Self, size : Int32) -> Unit raise {
  reset_discretized_barrier(self, self.vanilla, size)
}

///|
pub fn DiscretizedBarrierOption::check_barrier(
  self : Self,
  optvalues : @linear_algebra.QlArray,
  grid : @linear_algebra.QlArray,
) -> Unit raise {
  let times = self.stopping_times
  let now = @lattice.DiscretizedAsset::time(self)
  let end_time = self.base.is_on_time(times[times.length() - 1])
  let exercise = @valuation.OptionInstrument::exercise(self.arguments)
  let stopping_time = match exercise.type_() {
    American => {
      @base.ql_require(
        times.length() >= 2,
        "specify two stopping dates for American exercise",
      )
      now <= times[1] && now >= times[0]
    }
    European => self.base.is_on_time(times[0])
    Bermudan =>
      for time in times {
        if self.base.is_on_time(time) {
          break true
        }
      } nobreak {
        false
      }
  }
  let { barrier_type, barrier, rebate, payoff, .. } = self.arguments
  let vanilla = @lattice.DiscretizedAsset::values(self.vanilla)
  let knock_in = barrier_type == @instruments.DownIn ||
    barrier_type == @instruments.UpIn
  let down = barrier_type == @instruments.DownIn ||
    barrier_type == @instruments.DownOut
  for j in 0..<optvalues.length() {
    let spot = grid[j]
    let hit = if down { spot <= barrier } else { spot >= barrier }
    if knock_in {
      if hit {
        optvalues[j] = if stopping_time {
          vanilla[j].max(@valuation.Payoff::evaluate(payoff, spot))
        } else {
          vanilla[j]
        }
      } else if end_time {
        optvalues[j] = rebate
      }
    } else if hit {
      optvalues[j] = rebate
    } else if stopping_time {
      optvalues[j] = optvalues[j].max(@valuation.Payoff::evaluate(payoff, spot))
    }
  }
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedBarrierOption with fn base(
  self,
) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedBarrierOption with fn reset(
  self,
  size,
) raise {
  self.reset(size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedBarrierOption with fn mandatory_times(
  self,
) raise {
  self.mandatory_times()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedBarrierOption with fn post_adjust_values_impl(
  self,
) raise {
  let now = @lattice.DiscretizedAsset::time(self)
  match self.arguments.barrier_type {
    DownIn | UpIn => @lattice.DiscretizedAsset::rollback(self.vanilla, now)
    _ => ()
  }
  let grid = barrier_lattice(self).grid(now)
  self.check_barrier(@lattice.DiscretizedAsset::values_mut(self), grid)
}

///|
pub struct DiscretizedDermanKaniBarrierOption {
  priv base : @lattice.DiscretizedAssetBase
  priv unenhanced : DiscretizedBarrierOption
}

///|
pub fn DiscretizedDermanKaniBarrierOption::new(
  arguments : @options.BarrierOptionArguments,
  process : &@processes.StochasticProcess,
  grid? : @lattice.TimeGrid,
) -> Self raise @base.QlError {
  {
    base: @lattice.DiscretizedAssetBase::new(),
    unenhanced: DiscretizedBarrierOption::new(arguments, process, grid?),
  }
}

///|
pub fn DiscretizedDermanKaniBarrierOption::mandatory_times(
  self : Self,
) -> Array[Double] {
  self.unenhanced.mandatory_times()
}

///|
pub fn DiscretizedDermanKaniBarrierOption::reset(
  self : Self,
  size : Int32,
) -> Unit raise {
  reset_discretized_barrier(self, self.unenhanced, size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniBarrierOption with fn base(
  self,
) {
  self.base
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniBarrierOption with fn reset(
  self,
  size,
) raise {
  self.reset(size)
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniBarrierOption with fn mandatory_times(
  self,
) raise {
  self.mandatory_times()
}

///|
pub impl @lattice.DiscretizedAsset for DiscretizedDermanKaniBarrierOption with fn post_adjust_values_impl(
  self,
) raise {
  let now = @lattice.DiscretizedAsset::time(self)
  @lattice.DiscretizedAsset::rollback(self.unenhanced, now)
  let grid = barrier_lattice(self).grid(now)
  let optvalues = @lattice.DiscretizedAsset::values_mut(self)
  let arguments = self.unenhanced.arguments
  let { barrier_type, barrier, rebate, .. } = arguments
  let values = @lattice.DiscretizedAsset::values(self.unenhanced)
  let vanilla = @lattice.DiscretizedAsset::values(self.unenhanced.vanilla)
  for j in 0..<(optvalues.length() - 1) {
    let low = grid[j]
    let high = grid[j + 1]
    let ltob = barrier - low
    let htob = high - barrier
    let htol = high - low
    match barrier_type {
      DownIn | DownOut if low <= barrier && high > barrier => {
        let hit = if barrier_type == DownIn { vanilla[j + 1] } else { rebate }
        optvalues[j + 1] = (0.0 : Double).max(
          (ltob * hit + htob * values[j + 1]) / htol,
        )
      }
      UpIn | UpOut if low < barrier && high >= barrier => {
        let hit = if barrier_type == UpIn { vanilla[j] } else { rebate }
        optvalues[j] = (0.0 : Double).max(
          (ltob * values[j] + htob * hit) / htol,
        )
      }
      _ => ()
    }
  }
  self.unenhanced.check_barrier(optvalues, grid)
}
