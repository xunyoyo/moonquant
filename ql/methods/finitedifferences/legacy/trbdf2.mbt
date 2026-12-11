// Ported from QuantLib v1.44 ql/methods/finitedifferences/trbdf2.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Fabien Le Floc'h

///|
/// TR-BDF2 scheme for the deprecated finite-difference framework.
/// The template aliases are specialized to this package's
/// TridiagonalOperator, QlArray, and boundary-condition types.
pub struct TRBDF2 {
  priv alpha_ : @base.Real
  priv operator_ : @tridiagonal.TridiagonalOperator
  priv identity_ : @tridiagonal.TridiagonalOperator
  priv mut explicit_trapezoidal_part_ : @tridiagonal.TridiagonalOperator
  priv mut explicit_bdf2_part_full_ : @tridiagonal.TridiagonalOperator
  priv mut explicit_bdf2_part_mid_ : @tridiagonal.TridiagonalOperator
  priv mut implicit_part_ : @tridiagonal.TridiagonalOperator
  priv mut dt_ : @base.Time
  priv boundary_conditions_ : BCSet
  priv mut initial_values_ : @linear_algebra.QlArray
}

///|
/// Constructs a TR-BDF2 scheme with alpha equal to 2 - sqrt(2).
pub fn TRBDF2::new(
  operator : @tridiagonal.TridiagonalOperator,
  boundary_conditions : BCSet,
) -> TRBDF2 raise @base.QlError {
  let identity = @tridiagonal.TridiagonalOperator::identity(operator.size())
  let trapezoidal_explicit = @tridiagonal.TridiagonalOperator::identity(
    operator.size(),
  )
  let bdf_full = @tridiagonal.TridiagonalOperator::identity(operator.size())
  let bdf_mid = @tridiagonal.TridiagonalOperator::identity(operator.size())
  let implicit_part = @tridiagonal.TridiagonalOperator::identity(
    operator.size(),
  )
  {
    alpha_: 2.0 - 2.0.sqrt(),
    operator_: operator,
    identity_: identity,
    explicit_trapezoidal_part_: trapezoidal_explicit,
    explicit_bdf2_part_full_: bdf_full,
    explicit_bdf2_part_mid_: bdf_mid,
    implicit_part_: implicit_part,
    dt_: 0.0,
    boundary_conditions_: boundary_conditions.copy(),
    initial_values_: @linear_algebra.QlArray::new(operator.size()),
  }
}

///|
/// Advances the array by one TR-BDF2 time step.
pub fn TRBDF2::step(
  self : TRBDF2,
  values : @linear_algebra.QlArray,
  time : @base.Time,
) -> Unit raise {
  self.initial_values_ = values.copy()
  for boundary in self.boundary_conditions_ {
    boundary.set_time(time)
  }

  if self.operator_.is_time_dependent() {
    self.operator_.set_time(time)
    self.explicit_trapezoidal_part_ = self.identity_ -
      self.operator_.mul_scalar(0.5 * self.alpha_ * self.dt_)
  }
  for boundary in self.boundary_conditions_ {
    boundary.apply_before_applying(self.explicit_trapezoidal_part_)
  }
  let trapezoidal_explicit = self.explicit_trapezoidal_part_.apply_to(values)
  for i = 0; i < values.length(); i = i + 1 {
    values[i] = trapezoidal_explicit[i]
  }
  for boundary in self.boundary_conditions_ {
    boundary.apply_after_applying(values)
  }

  if self.operator_.is_time_dependent() {
    self.operator_.set_time(time - self.dt_)
    self.implicit_part_ = self.identity_ +
      self.operator_.mul_scalar(0.5 * self.alpha_ * self.dt_)
  }
  for boundary in self.boundary_conditions_ {
    boundary.apply_before_solving(self.implicit_part_, values)
  }
  self.implicit_part_.solve_for_into(values, values)
  for boundary in self.boundary_conditions_ {
    boundary.apply_after_solving(values)
  }

  if self.operator_.is_time_dependent() {
    self.operator_.set_time(time)
  }
  for boundary in self.boundary_conditions_ {
    boundary.apply_before_applying(self.explicit_bdf2_part_full_)
  }
  let b0 = self.explicit_bdf2_part_full_.apply_to(self.initial_values_)
  for boundary in self.boundary_conditions_ {
    boundary.apply_after_applying(b0)
  }

  for boundary in self.boundary_conditions_ {
    boundary.apply_before_applying(self.explicit_bdf2_part_mid_)
  }
  let b1 = self.explicit_bdf2_part_mid_.apply_to(values)
  for boundary in self.boundary_conditions_ {
    boundary.apply_after_applying(b1)
  }
  let combined = b0 + b1
  for i = 0; i < values.length(); i = i + 1 {
    values[i] = combined[i]
  }

  for boundary in self.boundary_conditions_ {
    boundary.apply_before_solving(self.implicit_part_, values)
  }
  self.implicit_part_.solve_for_into(values, values)
  for boundary in self.boundary_conditions_ {
    boundary.apply_after_solving(values)
  }
}

///|
/// Sets the time step and precomputes the TR-BDF2 operators.
pub fn TRBDF2::set_step(
  self : TRBDF2,
  dt : @base.Time,
) -> Unit raise @base.QlError {
  self.dt_ = dt
  self.implicit_part_ = self.identity_ +
    self.operator_.mul_scalar(0.5 * self.alpha_ * self.dt_)
  self.explicit_trapezoidal_part_ = self.identity_ -
    self.operator_.mul_scalar(0.5 * self.alpha_ * self.dt_)
  self.explicit_bdf2_part_full_ = self.identity_.mul_scalar(
    -((1.0 - self.alpha_) * (1.0 - self.alpha_)) /
    (self.alpha_ * (2.0 - self.alpha_)),
  )
  self.explicit_bdf2_part_mid_ = self.identity_.mul_scalar(
    1.0 / (self.alpha_ * (2.0 - self.alpha_)),
  )
}
