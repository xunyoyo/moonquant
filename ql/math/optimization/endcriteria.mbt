// Ported from QuantLib v1.44 ql/math/optimization/endcriteria.hpp and .cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006, 2007 Ferdinando Ametrano
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré

///|
/// End states for an optimization process.
pub(all) enum Type {
  None
  MaxIterations
  StationaryPoint
  StationaryFunctionValue
  StationaryFunctionAccuracy
  ZeroGradientNorm
  FunctionEpsilonTooSmall
  Unknown
}

///|
pub impl Show for Type with fn to_string(self) -> String {
  match self {
    None => "None"
    MaxIterations => "MaxIterations"
    StationaryPoint => "StationaryPoint"
    StationaryFunctionValue => "StationaryFunctionValue"
    StationaryFunctionAccuracy => "StationaryFunctionAccuracy"
    ZeroGradientNorm => "ZeroGradientNorm"
    FunctionEpsilonTooSmall => "FunctionEpsilonTooSmall"
    Unknown => "Unknown"
  }
}

///|
/// Criteria used to stop an optimization process.
pub struct EndCriteria {
  priv max_iterations : Int32
  priv max_stationary_state_iterations : Int32
  priv root_epsilon : Double
  priv function_epsilon : Double
  priv gradient_norm_epsilon : Double
}

///|
pub fn EndCriteria::new(
  max_iterations : Int32,
  max_stationary_state_iterations : Int32,
  root_epsilon : Double,
  function_epsilon : Double,
  gradient_norm_epsilon : Double,
) -> EndCriteria raise @base.QlError {
  let max_stationary_state_iterations = if @base.is_null(
      max_stationary_state_iterations,
    ) {
    let half_iterations = max_iterations / 2
    if half_iterations < 100 {
      half_iterations
    } else {
      100
    }
  } else {
    max_stationary_state_iterations
  }
  @base.ql_require(
    max_stationary_state_iterations > 1,
    "maxStationaryStateIterations_ ({max_stationary_state_iterations}) must be greater than one",
  )
  @base.ql_require(
    max_stationary_state_iterations < max_iterations,
    "maxStationaryStateIterations_ ({max_stationary_state_iterations}) must be less than maxIterations_ ({max_iterations})",
  )
  let gradient_norm_epsilon = if @base.is_null(gradient_norm_epsilon) {
    function_epsilon
  } else {
    gradient_norm_epsilon
  }
  {
    max_iterations,
    max_stationary_state_iterations,
    root_epsilon,
    function_epsilon,
    gradient_norm_epsilon,
  }
}

///|
pub fn EndCriteria::max_iterations(self : EndCriteria) -> Int32 {
  self.max_iterations
}

///|
pub fn EndCriteria::max_stationary_state_iterations(
  self : EndCriteria,
) -> Int32 {
  self.max_stationary_state_iterations
}

///|
pub fn EndCriteria::root_epsilon(self : EndCriteria) -> Double {
  self.root_epsilon
}

///|
pub fn EndCriteria::function_epsilon(self : EndCriteria) -> Double {
  self.function_epsilon
}

///|
pub fn EndCriteria::gradient_norm_epsilon(self : EndCriteria) -> Double {
  self.gradient_norm_epsilon
}

///|
pub fn EndCriteria::check_max_iterations(
  self : EndCriteria,
  iteration : Int32,
  ec_type : @ref.Ref[Type],
) -> Bool {
  if iteration < self.max_iterations {
    false
  } else {
    ec_type.val = MaxIterations
    true
  }
}

///|
pub fn EndCriteria::check_stationary_point(
  self : EndCriteria,
  x_old : Double,
  x_new : Double,
  stat_state_iterations : @ref.Ref[Int32],
  ec_type : @ref.Ref[Type],
) -> Bool {
  if (x_new - x_old).abs() >= self.root_epsilon {
    stat_state_iterations.val = 0
    false
  } else {
    stat_state_iterations.val += 1
    if stat_state_iterations.val <= self.max_stationary_state_iterations {
      false
    } else {
      ec_type.val = StationaryPoint
      true
    }
  }
}

///|
pub fn EndCriteria::check_stationary_function_value(
  self : EndCriteria,
  fx_old : Double,
  fx_new : Double,
  stat_state_iterations : @ref.Ref[Int32],
  ec_type : @ref.Ref[Type],
) -> Bool {
  if (fx_new - fx_old).abs() >= self.function_epsilon {
    stat_state_iterations.val = 0
    false
  } else {
    stat_state_iterations.val += 1
    if stat_state_iterations.val <= self.max_stationary_state_iterations {
      false
    } else {
      ec_type.val = StationaryFunctionValue
      true
    }
  }
}

///|
pub fn EndCriteria::check_stationary_function_accuracy(
  self : EndCriteria,
  f : Double,
  positive_optimization : Bool,
  ec_type : @ref.Ref[Type],
) -> Bool {
  if !positive_optimization || f >= self.function_epsilon {
    false
  } else {
    ec_type.val = StationaryFunctionAccuracy
    true
  }
}

///|
pub fn EndCriteria::check_zero_gradient_norm(
  self : EndCriteria,
  gradient_norm : Double,
  ec_type : @ref.Ref[Type],
) -> Bool {
  if gradient_norm >= self.gradient_norm_epsilon {
    false
  } else {
    ec_type.val = ZeroGradientNorm
    true
  }
}

///|
pub fn EndCriteria::check(
  self : EndCriteria,
  iteration : Int32,
  stat_state_iterations : @ref.Ref[Int32],
  positive_optimization : Bool,
  fold : Double,
  _normg_old : Double,
  fnew : Double,
  normgnew : Double,
  ec_type : @ref.Ref[Type],
) -> Bool {
  self.check_max_iterations(iteration, ec_type) ||
  self.check_stationary_function_value(
    fold, fnew, stat_state_iterations, ec_type,
  ) ||
  self.check_stationary_function_accuracy(fnew, positive_optimization, ec_type) ||
  self.check_zero_gradient_norm(normgnew, ec_type)
}

///|
pub fn EndCriteria::succeeded(_ec_type : Type) -> Bool {
  match _ec_type {
    StationaryPoint | StationaryFunctionValue | StationaryFunctionAccuracy =>
      true
    _ => false
  }
}
