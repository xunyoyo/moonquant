// Ported from QuantLib v1.44 ql/termstructures/localbootstrap.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Simon Ibbotson

///|
/// The interpolation hooks required by LocalBootstrap. These correspond to
/// `Interpolator::requiredPoints`, `dataSizeAdjustment`, and
/// `localInterpolate` in C++.
pub(open) trait LocalBootstrapInterpolator {
  fn required_points(Self) -> Int32
  fn data_size_adjustment(Self) -> Int32
  /// Builds a local interpolation using `times` as the selected x prefix and
  /// `data` as the curve-owned mutable y buffer. Implementations must retain
  /// that y buffer so `Interpolation::update` sees solver trial writes.
  fn local_interpolate(
    Self,
    Array[Double],
    Array[Double],
    Int32,
    @interpolations.Interpolation,
    Int32,
  ) -> @interpolations.Interpolation raise @base.QlError
}

///|
pub impl LocalBootstrapInterpolator for @interpolations.ConvexMonotone with fn required_points(
  _,
) {
  @interpolations.CONVEX_MONOTONE_REQUIRED_POINTS
}

///|
pub impl LocalBootstrapInterpolator for @interpolations.ConvexMonotone with fn data_size_adjustment(
  _,
) {
  @interpolations.CONVEX_MONOTONE_DATA_SIZE_ADJUSTMENT
}

///|
pub impl LocalBootstrapInterpolator for @interpolations.ConvexMonotone with fn local_interpolate(
  self,
  times,
  data,
  localisation,
  previous,
  final_size,
) raise {
  @interpolations.ConvexMonotone::local_interpolate(
    self, times, data, localisation, previous, final_size,
  )
}

///|
/// Curve-specific initial values and updates used by LocalBootstrap.
pub(open) trait LocalBootstrapTraits {
  fn initial_date(Self, &LocalBootstrapCurve) -> @time.Date raise @base.QlError
  fn initial_value(Self, &LocalBootstrapCurve) -> Double
  fn guess(Self, Int32, &LocalBootstrapCurve, Bool, Int32) -> Double raise @base.QlError
  fn update_guess(Self, Array[Double], Double, Int32) -> Unit
}

///|
/// Curve state accessed by LocalBootstrap. The mutating methods correspond to
/// protected C++ curve members that are exposed to downstream implementations.
pub(open) trait LocalBootstrapCurve: @curvebase.TermStructure {
  fn instruments(Self) -> Array[&BootstrapHelper]
  fn set_instruments(Self, Array[&BootstrapHelper]) -> Unit
  fn dates(Self) -> Array[@time.Date]
  fn set_dates(Self, Array[@time.Date]) -> Unit
  fn times(Self) -> Array[Double]
  fn set_times(Self, Array[Double]) -> Unit
  fn data(Self) -> Array[Double]
  /// Returns the curve-owned mutable data buffer used by interpolation.
  /// C++ `data_` is protected and is updated in place during solver trials.
  fn data_buffer(Self) -> Array[Double]
  fn set_data(Self, Array[Double]) -> Unit
  fn accuracy(Self) -> Double
  fn interpolation(Self) -> @interpolations.Interpolation
  fn set_interpolation(Self, @interpolations.Interpolation) -> Unit
  fn interpolator(Self) -> &LocalBootstrapInterpolator
  fn traits(Self) -> &LocalBootstrapTraits
}

///|
/// Deprecated since QuantLib 1.40. Use SimpleCostFunction for new code.
pub struct PenaltyFunction {
  priv curve_ : &LocalBootstrapCurve
  priv initial_index_ : Int32
  priv localisation_ : Int32
  priv helpers_ : Array[&BootstrapHelper]
  priv helper_start_ : Int32
}

///|
/// Creates a penalty function over the helper range `[helper_start, helper_end)`.
/// The range indices adapt the C++ helper iterators to MoonBit arrays.
pub fn PenaltyFunction::new(
  curve : &LocalBootstrapCurve,
  initial_index : Int32,
  helpers : Array[&BootstrapHelper],
  helper_start : Int32,
  helper_end : Int32,
) -> PenaltyFunction raise @base.QlError {
  @base.ql_require(
    helper_start >= 0 &&
    helper_start <= helper_end &&
    helper_end <= helpers.length(),
    "invalid helper range",
  )
  {
    curve_: curve,
    initial_index_: initial_index,
    localisation_: helper_end - helper_start,
    helpers_: helpers,
    helper_start_: helper_start,
  }
}

///|
/// Applies trial values to curve data and refreshes the installed interpolation.
fn PenaltyFunction::update_curve(
  self : PenaltyFunction,
  x : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  let data = self.curve_.data_buffer()
  let traits = self.curve_.traits()
  for i in 0..<x.length() {
    traits.update_guess(data, x[i], self.initial_index_ + i)
  }
  self.curve_.interpolation().update()
}

///|
/// Returns the sum of absolute quote errors, as in deprecated C++ value().
pub fn PenaltyFunction::value(
  self : PenaltyFunction,
  x : @linear_algebra.QlArray,
) -> Double raise @base.QlError {
  self.update_curve(x)
  let mut penalty = 0.0
  for i in 0..<self.localisation_ {
    penalty += self.helpers_[self.helper_start_ + i].quote_error().abs()
  }
  penalty
}

///|
/// Returns the absolute quote error for each helper in the configured range.
pub fn PenaltyFunction::values(
  self : PenaltyFunction,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise @base.QlError {
  self.update_curve(x)
  let penalties = @linear_algebra.QlArray::new(self.localisation_)
  for i in 0..<self.localisation_ {
    penalties.set(i, self.helpers_[self.helper_start_ + i].quote_error().abs())
  }
  penalties
}

///|
pub impl @optimization.CostFunction for PenaltyFunction with fn value(self, x) raise {
  PenaltyFunction::value(self, x)
}

///|
pub impl @optimization.CostFunction for PenaltyFunction with fn values(self, x) raise {
  PenaltyFunction::values(self, x)
}

///|
/// Localised-term-structure bootstrapper for curves with local interpolation.
pub struct LocalBootstrap {
  priv mut ts_ : &LocalBootstrapCurve?
  priv localisation_ : Int32
  priv force_positive_ : Bool
  priv accuracy_ : Double
  priv mut valid_curve_ : Bool
}

///|
/// Creates a local bootstrapper. Defaults match the C++ constructor.
pub fn LocalBootstrap::new(
  localisation~ : Int32 = 2,
  force_positive~ : Bool = true,
  accuracy~ : Double = @base.null(),
) -> LocalBootstrap {
  {
    ts_: None,
    localisation_: localisation,
    force_positive_: force_positive,
    accuracy_: accuracy,
    valid_curve_: false,
  }
}

///|
/// Attaches a curve and registers each bootstrap helper as an observable.
pub fn LocalBootstrap::setup(
  self : LocalBootstrap,
  ts : &LocalBootstrapCurve,
) -> Unit raise @base.QlError {
  self.ts_ = Some(ts)
  let instruments = ts.instruments()
  let n = instruments.length()
  let localisation = self.localisation_
  let required_points = ts.interpolator().required_points()
  @base.ql_require(
    n >= required_points,
    "not enough instruments: \{n} provided, \{required_points} required",
  )
  @base.ql_require(localisation > 0, "localisation must be positive")
  @base.ql_require(
    n > localisation,
    "not enough instruments: \{n} provided, \{localisation} required.",
  )
  let curve_node = @observe.Observable::node(ts)
  for helper in instruments {
    curve_node.register_with_observables(@observe.Observable::node(helper))
  }
}

///|
/// Fits each local interpolation segment to the corresponding market quotes.
pub fn LocalBootstrap::calculate(self : LocalBootstrap) -> Unit raise {
  self.valid_curve_ = false
  let ts = match self.ts_ {
    Some(ts) => ts
    None => @base.ql_fail("bootstrap curve not set")
  }
  let instruments = ts.instruments()
  let n_insts = instruments.length()

  let keyed = Array(capacity=n_insts)
  for helper in instruments {
    keyed.push((helper.pillar_date(), helper))
  }
  keyed.sort_by((left, right) => {
    if left.0 < right.0 {
      -1
    } else if left.0 > right.0 {
      1
    } else {
      0
    }
  })
  let instruments = keyed.map(pair => pair.1)
  ts.set_instruments(instruments)

  for i in 1..<n_insts {
    let m1 = instruments[i - 1].pillar_date()
    let m2 = instruments[i].pillar_date()
    @base.ql_require(
      m1 != m2,
      "two instruments have the same pillar date (\{m1})",
    )
  }

  for i in 0..<n_insts {
    let helper = instruments[i]
    if !@quotes.Quote::is_valid(helper.quote().get()) {
      let maturity = helper.maturity_date()
      let pillar = helper.pillar_date()
      @base.ql_require(
        false,
        "\{@base.ordinal(i + 1)} instrument (maturity: \{maturity}, pillar: \{pillar}) has an invalid quote",
      )
    }
  }

  for helper in instruments {
    helper.set_term_structure(Some(ts))
  }

  if self.valid_curve_ {
    let data_size = ts.data().length()
    @base.ql_ensure(
      data_size == n_insts + 1,
      "dimension mismatch: expected \{n_insts + 1}, actual \{data_size}",
    )
  } else {
    let data = Array::make(n_insts + 1, 0.0)
    data[0] = ts.traits().initial_value(ts)
    ts.set_data(data)
  }

  let data = ts.data_buffer()
  let dates : Array[@time.Date] = Array::make(n_insts + 1, @base.null())
  let times = Array::make(n_insts + 1, 0.0)
  dates[0] = ts.traits().initial_date(ts)
  times[0] = @curvebase.TermStructure::time_from_reference(ts, dates[0])
  for i in 0..<n_insts {
    let date = instruments[i].pillar_date()
    dates[i + 1] = date
    times[i + 1] = @curvebase.TermStructure::time_from_reference(ts, date)
    if !self.valid_curve_ {
      data[i + 1] = data[i]
    }
  }
  ts.set_dates(dates)
  ts.set_times(times)

  let accuracy = if !@base.is_null(self.accuracy_) {
    self.accuracy_
  } else {
    ts.accuracy()
  }
  let solver = @optimization.LevenbergMarquardt::new(
    epsfcn=accuracy,
    xtol=accuracy,
    gtol=accuracy,
  )
  let end_criteria = @optimization.EndCriteria::new(100, 10, 0.0, accuracy, 0.0)
  let solver_constraint = if self.force_positive_ {
    @optimization.PositiveConstraint::new()
  } else {
    @optimization.NoConstraint::new()
  }

  let interpolator = ts.interpolator()
  let traits = ts.traits()
  let localisation = self.localisation_
  let data_adjust = interpolator.data_size_adjustment()
  let mut i_inst = localisation - 1
  while i_inst < n_insts {
    let initial_data_pt = i_inst + 1 - localisation + data_adjust
    let start_array = Array::make(localisation + 1 - data_adjust, 0.0)
    let n_start = start_array.length()
    for j in 0..<(n_start - 1) {
      start_array[j] = data[initial_data_pt + j]
    }

    let local_times = Array::make(i_inst + 2, 0.0)
    let all_times = ts.times()
    for j in 0..<(i_inst + 2) {
      local_times[j] = all_times[j]
    }
    let interpolation = interpolator.local_interpolate(
      local_times,
      data,
      localisation,
      ts.interpolation(),
      n_insts + 1,
    )
    ts.set_interpolation(interpolation)

    if i_inst >= localisation {
      start_array[localisation - data_adjust] = traits.guess(
        i_inst, ts, false, 0,
      )
    } else {
      start_array[localisation - data_adjust] = data[0]
    }

    let current_cost = @optimization.SimpleCostFunction::new(x => {
      for i in 0..<x.length() {
        traits.update_guess(data, x[i], initial_data_pt + i)
      }
      ts.interpolation().update()

      let penalties = @linear_algebra.QlArray::new(localisation)
      let helpers_end = i_inst + 1
      for i in 0..<localisation {
        penalties.set(
          i,
          instruments[helpers_end - localisation + i].quote_error(),
        )
      }
      penalties
    })
    let initial_value = @linear_algebra.QlArray::new(start_array.length())
    for i in 0..<start_array.length() {
      initial_value.set(i, start_array[i])
    }
    let problem = @optimization.Problem::new(
      current_cost,
      solver_constraint,
      initial_value~,
    )
    let end_type = solver.minimize(problem, end_criteria)
    @base.ql_require(
      @optimization.EndCriteria::succeeded(end_type),
      "Unable to strip yieldcurve to required accuracy: \{end_type}",
    )
    i_inst += 1
  }
  self.valid_curve_ = true
}
