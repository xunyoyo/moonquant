// Ported from QuantLib v1.44 ql/methods/finitedifferences/mixedscheme.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2002, 2003 Ferdinando Ametrano
// Copyright (C) 2000, 2001, 2002, 2003 RiskMap srl

///|
/// Mixed explicit/implicit scheme for the deprecated finite-difference
/// framework. O remains the concrete operator type selected by the caller.
pub struct MixedScheme[O] {
  operator_ : O
  identity_ : O
  mut explicit_part_ : O
  mut implicit_part_ : O
  mut dt_ : @base.Time
  theta_ : @base.Real
  boundary_conditions_ : BCSet
}

///|
/// Constructs the mixed scheme. Public mutable fields correspond to C++
/// protected members so derived evolvers can access and update the scheme state.
pub fn[O : FiniteDifferenceOperator] MixedScheme::new(
  operator : O,
  theta : @base.Real,
  boundary_conditions : BCSet,
) -> MixedScheme[O] raise @base.QlError {
  let identity = FiniteDifferenceOperator::identity(operator)
  let explicit_part = FiniteDifferenceOperator::identity(operator)
  let implicit_part = FiniteDifferenceOperator::identity(operator)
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
pub fn[O : FiniteDifferenceOperator] MixedScheme::step(
  self : MixedScheme[O],
  values : @linear_algebra.QlArray,
  time : @base.Time,
) -> Unit raise {
  for boundary in self.boundary_conditions_ {
    boundary.set_time(time)
  }

  if self.theta_ != 1.0 {
    if FiniteDifferenceOperator::is_time_dependent(self.operator_) {
      FiniteDifferenceOperator::set_time(self.operator_, time)
      self.explicit_part_ = FiniteDifferenceOperator::sub(
        self.identity_,
        FiniteDifferenceOperator::mul_scalar(
          self.operator_,
          (1.0 - self.theta_) * self.dt_,
        ),
      )
    }
    for boundary in self.boundary_conditions_ {
      FiniteDifferenceOperator::apply_boundary_before_applying(
        self.explicit_part_,
        boundary,
      )
    }
    let result = FiniteDifferenceOperator::apply_to(self.explicit_part_, values)
    for i = 0; i < values.length(); i = i + 1 {
      values[i] = result[i]
    }
    for boundary in self.boundary_conditions_ {
      FiniteDifferenceOperator::apply_boundary_after_applying(
        self.explicit_part_,
        boundary,
        values,
      )
    }
  }

  if self.theta_ != 0.0 {
    if FiniteDifferenceOperator::is_time_dependent(self.operator_) {
      FiniteDifferenceOperator::set_time(self.operator_, time - self.dt_)
      self.implicit_part_ = FiniteDifferenceOperator::add(
        self.identity_,
        FiniteDifferenceOperator::mul_scalar(
          self.operator_,
          self.theta_ * self.dt_,
        ),
      )
    }
    for boundary in self.boundary_conditions_ {
      FiniteDifferenceOperator::apply_boundary_before_solving(
        self.implicit_part_,
        boundary,
        values,
      )
    }
    FiniteDifferenceOperator::solve_for_into(
      self.implicit_part_,
      values,
      values,
    )
    for boundary in self.boundary_conditions_ {
      FiniteDifferenceOperator::apply_boundary_after_solving(
        self.implicit_part_,
        boundary,
        values,
      )
    }
  }
}

///|
/// Sets the step size and precomputes the explicit and implicit operators.
pub fn[O : FiniteDifferenceOperator] MixedScheme::set_step(
  self : MixedScheme[O],
  dt : @base.Time,
) -> Unit raise @base.QlError {
  self.dt_ = dt
  if self.theta_ != 1.0 {
    self.explicit_part_ = FiniteDifferenceOperator::sub(
      self.identity_,
      FiniteDifferenceOperator::mul_scalar(
        self.operator_,
        (1.0 - self.theta_) * self.dt_,
      ),
    )
  }
  if self.theta_ != 0.0 {
    self.implicit_part_ = FiniteDifferenceOperator::add(
      self.identity_,
      FiniteDifferenceOperator::mul_scalar(
        self.operator_,
        self.theta_ * self.dt_,
      ),
    )
  }
}
