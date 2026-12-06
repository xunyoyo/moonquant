// Ported from QuantLib v1.44 ql/math/integrals/fourierintegration.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/fourierintegration.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2004, 2005, 2008 Klaus Spanderen
// Copyright (C) 2007 StatPro Italia srl

///|
priv enum FourierIntegrationAlgorithm {
  Laguerre(GaussianQuadrature)
  TransformedQuadrature(GaussianQuadrature)
  Adaptive(&Integrator)
  Discrete(&Integrator)
  ExpSinh(&Integrator)
  TanhSinh(&Integrator)
}

///|
/// Integrates characteristic-function payoff transforms over the half-line.
pub struct FourierIntegration {
  priv algorithm : FourierIntegrationAlgorithm
}

///|
pub fn FourierIntegration::gauss_laguerre(
  integration_order~ : @base.Size = 128,
) -> FourierIntegration raise @base.QlError {
  @base.ql_require(
    integration_order <= 192,
    "maximum integraton order (192) exceeded",
  )
  {
    algorithm: Laguerre(
      QuadratureRule::rule(GaussLaguerreIntegration::new(integration_order)),
    ),
  }
}

///|
pub fn FourierIntegration::gauss_legendre(
  integration_order~ : @base.Size = 128,
) -> FourierIntegration raise @base.QlError {
  {
    algorithm: TransformedQuadrature(
      QuadratureRule::rule(GaussLegendreIntegration::new(integration_order)),
    ),
  }
}

///|
pub fn FourierIntegration::gauss_chebyshev(
  integration_order~ : @base.Size = 128,
) -> FourierIntegration raise @base.QlError {
  {
    algorithm: TransformedQuadrature(
      QuadratureRule::rule(GaussChebyshevIntegration::new(integration_order)),
    ),
  }
}

///|
pub fn FourierIntegration::gauss_chebyshev2nd(
  integration_order~ : @base.Size = 128,
) -> FourierIntegration raise @base.QlError {
  {
    algorithm: TransformedQuadrature(
      QuadratureRule::rule(GaussChebyshev2ndIntegration::new(integration_order)),
    ),
  }
}

///|
pub fn FourierIntegration::gauss_lobatto(
  rel_tolerance : Double,
  abs_tolerance : Double,
  max_evaluations~ : @base.Size = 1000,
  use_convergence_estimate~ : Bool = false,
) -> FourierIntegration raise @base.QlError {
  let integrator = GaussLobattoIntegral::new(
    max_evaluations,
    abs_tolerance,
    relative_accuracy=rel_tolerance,
    use_convergence_estimate~,
  )
  { algorithm: Adaptive(integrator), }
}

///|
pub fn FourierIntegration::gauss_kronrod(
  abs_tolerance : Double,
  max_evaluations~ : @base.Size = 1000,
) -> FourierIntegration raise @base.QlError {
  let integrator = GaussKronrodAdaptive::new(
    abs_tolerance,
    max_function_evaluations=max_evaluations,
  )
  { algorithm: Adaptive(integrator), }
}

///|
pub fn FourierIntegration::simpson(
  abs_tolerance : Double,
  max_evaluations~ : @base.Size = 1000,
) -> FourierIntegration raise @base.QlError {
  { algorithm: Adaptive(SimpsonIntegral::new(abs_tolerance, max_evaluations)), }
}

///|
pub fn FourierIntegration::trapezoid(
  abs_tolerance : Double,
  max_evaluations~ : @base.Size = 1000,
) -> FourierIntegration raise @base.QlError {
  let integrator = TrapezoidIntegral::new(
    abs_tolerance,
    max_evaluations,
    Default::new(),
  )
  { algorithm: Adaptive(integrator), }
}

///|
pub fn FourierIntegration::discrete_simpson(
  evaluations~ : @base.Size = 1000,
) -> FourierIntegration raise @base.QlError {
  { algorithm: Discrete(DiscreteSimpsonIntegrator::new(evaluations)), }
}

///|
pub fn FourierIntegration::discrete_trapezoid(
  evaluations~ : @base.Size = 1000,
) -> FourierIntegration raise @base.QlError {
  { algorithm: Discrete(DiscreteTrapezoidIntegrator::new(evaluations)), }
}

///|
pub fn FourierIntegration::exp_sinh(
  rel_tolerance~ : Double = 1.0e-8,
) -> FourierIntegration raise @base.QlError {
  {
    algorithm: ExpSinh(ExpSinhIntegral::new(relative_tolerance=rel_tolerance)),
  }
}

///|
pub fn FourierIntegration::tanh_sinh(
  rel_tolerance~ : Double = 1.0e-8,
) -> FourierIntegration raise @base.QlError {
  {
    algorithm: TanhSinh(TanhSinhIntegral::new(relative_tolerance=rel_tolerance)),
  }
}

///|
pub fn FourierIntegration::number_of_evaluations(
  self : FourierIntegration,
) -> @base.Size {
  match self.algorithm {
    Laguerre(quadrature) | TransformedQuadrature(quadrature) =>
      quadrature.order()
    Adaptive(integrator)
    | Discrete(integrator)
    | ExpSinh(integrator)
    | TanhSinh(integrator) => integrator.number_of_evaluations()
  }
}

///|
pub fn FourierIntegration::is_adaptive_integration(
  self : FourierIntegration,
) -> Bool {
  match self.algorithm {
    Adaptive(_) | ExpSinh(_) | TanhSinh(_) => true
    Laguerre(_) | TransformedQuadrature(_) | Discrete(_) => false
  }
}

///|
fn fourier_unit_integrand(
  c_inf : Double,
  f : (Double) -> Double raise,
  x : Double,
) -> Double raise {
  let denominator = x * c_inf
  if denominator > @base.QL_EPSILON {
    f(-@core_math.ln(x) / c_inf) / denominator
  } else {
    0.0
  }
}

///|
/// Uses the selected rule's domain and applies a finite bound when the rule supports it.
pub fn FourierIntegration::calculate(
  self : FourierIntegration,
  c_inf : Double,
  f : (Double) -> Double raise,
  max_bound? : () -> Double raise,
  scaling~ : Double = 1.0,
) -> Double raise {
  match self.algorithm {
    Laguerre(quadrature) => quadrature.call(f)
    TransformedQuadrature(quadrature) =>
      quadrature.call(x => {
        let denominator = (1.0 - x) * c_inf
        if denominator > @base.QL_EPSILON {
          f(-@core_math.ln(0.5 - 0.5 * x) / c_inf) / denominator
        } else {
          0.0
        }
      })
    ExpSinh(integrator) =>
      scaling * integrator.call(x => f(scaling * x), 0.0, @base.QL_MAX_REAL)
    TanhSinh(integrator) => integrator.call(f, 0.0, @base.QL_MAX_REAL)
    Adaptive(integrator) | Discrete(integrator) => {
      // QuantLib evaluates the callback once for the sentinel and again for the bound.
      if max_bound is Some(bound) && !@base.is_null(bound()) {
        return integrator.call(f, 0.0, bound())
      }
      match self.algorithm {
        Discrete(_) =>
          integrator.call(
            x => fourier_unit_integrand(c_inf, f, 1.0 - x),
            0.0,
            1.0,
          )
        _ => integrator.call(x => fourier_unit_integrand(c_inf, f, x), 0.0, 1.0)
      }
    }
  }
}

///|
/// The overload of calculate with a numeric upper bound.
pub fn FourierIntegration::calculate_with_bound(
  self : FourierIntegration,
  c_inf : Double,
  f : (Double) -> Double raise,
  max_bound : Double,
) -> Double raise {
  self.calculate(c_inf, f, max_bound=() => max_bound)
}

///|
priv struct FourierLimitEquation {
  value_at : (Double) -> Double
}

///|
impl @solvers1d.SolverFunction for FourierLimitEquation with fn value(self, u) {
  (self.value_at)(u)
}

///|
impl @solvers1d.SolverFunction for FourierLimitEquation with fn derivative(_, _) {
  None
}

///|
pub fn FourierIntegration::andersen_piterbarg_integration_limit(
  c_inf : Double,
  epsilon : Double,
  v0 : Double,
  t : Double,
) -> Double raise {
  let log_epsilon = @core_math.ln(epsilon)
  let guess = -log_epsilon / c_inf
  let equation : FourierLimitEquation = {
    value_at: u => c_inf * u + @core_math.ln(u) + log_epsilon,
  }
  let u_max = @solvers1d.Brent::new().solve_with_step(
    equation,
    @base.QL_EPSILON * guess,
    guess,
    0.1 * guess,
  )
  let variance = 0.5 * v0 * t
  let hat_guess = (-log_epsilon / variance).sqrt()
  let hat_equation : FourierLimitEquation = {
    value_at: u => variance * u * u + @core_math.ln(u) + log_epsilon,
  }
  let u_hat_max = @solvers1d.Brent::new().solve_with_step(
    hat_equation,
    @base.QL_EPSILON * hat_guess,
    hat_guess,
    0.001 * hat_guess,
  ) catch {
    @base.QlError::Requirement(_)
    | @base.QlError::Failure(_)
    | @base.QlError::Postcondition(_)
    | @base.QlError::Assertion(_) => return u_max
    error => raise error
  }
  if u_max < u_hat_max {
    u_hat_max
  } else {
    u_max
  }
}
