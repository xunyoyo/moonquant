// Ported from QuantLib v1.44 ql/methods/finitedifferences/mixedscheme.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Mixed explicit/implicit scheme for the deprecated finite-difference
/// framework. The template aliases are specialized to this package's
/// TridiagonalOperator, QlArray, and boundary-condition types.
pub struct MixedScheme {
  operator_ : @tridiagonal.TridiagonalOperator
  identity_ : @tridiagonal.TridiagonalOperator
  mut explicit_part_ : @tridiagonal.TridiagonalOperator
  mut implicit_part_ : @tridiagonal.TridiagonalOperator
  mut dt_ : @base.Time
  theta_ : @base.Real
  boundary_conditions_ : BCSet
}

///|
/// Constructs the mixed scheme. Public mutable fields correspond to C++
/// protected members so derived evolvers can access and update the scheme state.
pub fn MixedScheme::new(
  operator : @tridiagonal.TridiagonalOperator,
  theta : @base.Real,
  boundary_conditions : BCSet,
) -> MixedScheme raise @base.QlError {
  let identity = @tridiagonal.TridiagonalOperator::identity(operator.size())
  let explicit_part = @tridiagonal.TridiagonalOperator::identity(
    operator.size(),
  )
  let implicit_part = @tridiagonal.TridiagonalOperator::identity(
    operator.size(),
  )
  {
    operator_: operator,
    identity_: identity,
    explicit_part_: explicit_part,
    implicit_part_: implicit_part,
    dt_: 0.0,
    theta_: theta,
    boundary_conditions_: boundary_conditions.copy(),
  }
}

///|
/// Advances the array by one mixed explicit/implicit time step.
pub fn MixedScheme::step(
  self : MixedScheme,
  values : @linear_algebra.QlArray,
  time : @base.Time,
) -> Unit raise {
  for boundary in self.boundary_conditions_ {
    boundary.set_time(time)
  }

  if self.theta_ != 1.0 {
    if self.operator_.is_time_dependent() {
      self.operator_.set_time(time)
      self.explicit_part_ = self.identity_ -
        self.operator_.mul_scalar((1.0 - self.theta_) * self.dt_)
    }
    for boundary in self.boundary_conditions_ {
      boundary.apply_before_applying(self.explicit_part_)
    }
    let result = self.explicit_part_.apply_to(values)
    for i = 0; i < values.length(); i = i + 1 {
      values[i] = result[i]
    }
    for boundary in self.boundary_conditions_ {
      boundary.apply_after_applying(values)
    }
  }

  if self.theta_ != 0.0 {
    if self.operator_.is_time_dependent() {
      self.operator_.set_time(time - self.dt_)
      self.implicit_part_ = self.identity_ +
        self.operator_.mul_scalar(self.theta_ * self.dt_)
    }
    for boundary in self.boundary_conditions_ {
      boundary.apply_before_solving(self.implicit_part_, values)
    }
    self.implicit_part_.solve_for_into(values, values)
    for boundary in self.boundary_conditions_ {
      boundary.apply_after_solving(values)
    }
  }
}

///|
/// Sets the step size and precomputes the explicit and implicit operators.
pub fn MixedScheme::set_step(
  self : MixedScheme,
  dt : @base.Time,
) -> Unit raise @base.QlError {
  self.dt_ = dt
  if self.theta_ != 1.0 {
    self.explicit_part_ = self.identity_ -
      self.operator_.mul_scalar((1.0 - self.theta_) * self.dt_)
  }
  if self.theta_ != 0.0 {
    self.implicit_part_ = self.identity_ +
      self.operator_.mul_scalar(self.theta_ * self.dt_)
  }
}
