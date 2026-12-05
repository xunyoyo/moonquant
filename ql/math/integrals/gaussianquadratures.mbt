// Ported from QuantLib v1.44 ql/math/integrals/gaussianquadratures.hpp.
// Ported from QuantLib v1.44 ql/math/integrals/gaussianquadratures.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2005 Klaus Spanderen
// Copyright (C) 2005 Gary Kennedy

///|
/// A one dimensional Gaussian quadrature rule.
pub struct GaussianQuadrature {
  priv nodes : @linear_algebra.QlArray
  priv quadrature_weights : @linear_algebra.QlArray
}

///|
pub fn GaussianQuadrature::new(
  n : @base.Size,
  polynomial : &GaussianOrthogonalPolynomial,
) -> GaussianQuadrature raise @base.QlError {
  @base.ql_require(n > 0, "quadrature order must be positive")
  let diagonal = @linear_algebra.QlArray::new(n)
  let subdiagonal = @linear_algebra.QlArray::new(n - 1)
  for i in 1..<n {
    diagonal.set(i, polynomial.alpha(i))
    subdiagonal.set(i - 1, polynomial.beta(i).sqrt())
  }
  diagonal.set(0, polynomial.alpha(0))
  let decomposition = @linear_algebra.TqrEigenDecomposition::new(
    diagonal,
    subdiagonal,
    calc=@linear_algebra.OnlyFirstRowEigenVector,
    strategy=@linear_algebra.Overrelaxation,
  )
  let nodes = decomposition.eigenvalues()
  let first_row = decomposition.eigenvectors().row(0)
  let weights = @linear_algebra.QlArray::new(n)
  let mu0 = polynomial.mu_0()
  for i in 0..<n {
    let component = first_row[i]
    let weight_at_node = polynomial.w(nodes[i])
    let mut weight = if weight_at_node > 0.0 {
      mu0 * component * component / weight_at_node
    } else {
      @core_math.exp(
        @core_math.ln(mu0) +
        2.0 * @core_math.ln(component.abs()) -
        polynomial.log_w(nodes[i]),
      )
    }
    if !weight.is_finite() {
      if component != 0.0 {
        weight = @core_math.exp(
          @core_math.ln(mu0) +
          2.0 * @core_math.ln(component.abs()) -
          polynomial.log_w(nodes[i]),
        )
      }
      if !weight.is_finite() {
        weight = 0.0
      }
    }
    weights.set(i, weight)
  }
  { nodes, quadrature_weights: weights, }
}

///|
/// Applies the rule to a function.
pub fn GaussianQuadrature::call(
  self : GaussianQuadrature,
  f : (Double) -> Double raise,
) -> Double raise {
  let mut sum = 0.0
  let mut i = self.order() - 1
  while i >= 0 {
    sum += self.quadrature_weights[i] * f(self.nodes[i])
    i -= 1
  }
  sum
}

///|
pub fn GaussianQuadrature::order(self : GaussianQuadrature) -> @base.Size {
  self.nodes.length()
}

///|
/// Returns a copy of the weights. This follows K0033's value-return mapping
/// for C++ const references.
pub fn GaussianQuadrature::weights(
  self : GaussianQuadrature,
) -> @linear_algebra.QlArray {
  self.quadrature_weights.copy()
}

///|
/// Returns a copy of the nodes. This follows K0033's value-return mapping
/// for C++ const references.
pub fn GaussianQuadrature::x(
  self : GaussianQuadrature,
) -> @linear_algebra.QlArray {
  self.nodes.copy()
}

///|
/// Gauss-Laguerre integration with weight x^s exp(-x).
pub struct GaussLaguerreIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussLaguerreIntegration::new(
  n : @base.Size,
  s~ : Double = 0.0,
) -> GaussLaguerreIntegration raise @base.QlError {
  let polynomial = GaussLaguerrePolynomial::new(s~)
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Hermite integration with weight |x|^(2 mu) exp(-x^2).
pub struct GaussHermiteIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussHermiteIntegration::new(
  n : @base.Size,
  mu~ : Double = 0.0,
) -> GaussHermiteIntegration raise @base.QlError {
  let polynomial = GaussHermitePolynomial::new(mu~)
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Jacobi integration with weight (1-x)^alpha (1+x)^beta.
pub struct GaussJacobiIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussJacobiIntegration::new(
  n : @base.Size,
  alpha : Double,
  beta : Double,
) -> GaussJacobiIntegration raise @base.QlError {
  let polynomial = GaussJacobiPolynomial::new(alpha, beta)
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Hyperbolic integration with weight 1/cosh(x).
pub struct GaussHyperbolicIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussHyperbolicIntegration::new(
  n : @base.Size,
) -> GaussHyperbolicIntegration raise @base.QlError {
  let polynomial = GaussHyperbolicPolynomial::new()
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Legendre integration on [-1, 1].
pub struct GaussLegendreIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussLegendreIntegration::new(
  n : @base.Size,
) -> GaussLegendreIntegration raise @base.QlError {
  let polynomial = GaussLegendrePolynomial::new()
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Chebyshev integration of the first kind.
pub struct GaussChebyshevIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussChebyshevIntegration::new(
  n : @base.Size,
) -> GaussChebyshevIntegration raise @base.QlError {
  let polynomial = GaussJacobiPolynomial::new(-0.5, -0.5)
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Chebyshev integration of the second kind.
pub struct GaussChebyshev2ndIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussChebyshev2ndIntegration::new(
  n : @base.Size,
) -> GaussChebyshev2ndIntegration raise @base.QlError {
  let polynomial = GaussJacobiPolynomial::new(0.5, 0.5)
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
/// Gauss-Gegenbauer integration with parameter lambda.
pub struct GaussGegenbauerIntegration {
  priv rule : GaussianQuadrature
}

///|
pub fn GaussGegenbauerIntegration::new(
  n : @base.Size,
  lambda : Double,
) -> GaussGegenbauerIntegration raise @base.QlError {
  let polynomial = GaussJacobiPolynomial::new(lambda - 0.5, lambda - 0.5)
  { rule: GaussianQuadrature::new(n, polynomial), }
}

///|
pub(open) trait QuadratureRule {
  fn from_order(@base.Size) -> Self raise @base.QlError
  fn rule(Self) -> GaussianQuadrature
  fn call(Self, (Double) -> Double raise) -> Double raise = _
  fn order(Self) -> @base.Size = _
  fn weights(Self) -> @linear_algebra.QlArray = _
  fn x(Self) -> @linear_algebra.QlArray = _
}

///|
pub impl QuadratureRule for GaussLaguerreIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussLaguerreIntegration with fn from_order(n) {
  GaussLaguerreIntegration::new(n)
}

///|
pub impl QuadratureRule for GaussHermiteIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussHermiteIntegration with fn from_order(n) {
  GaussHermiteIntegration::new(n)
}

///|
pub impl QuadratureRule for GaussJacobiIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussJacobiIntegration with fn from_order(n) {
  GaussJacobiIntegration::new(n, 0.0, 0.0)
}

///|
pub impl QuadratureRule for GaussHyperbolicIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussHyperbolicIntegration with fn from_order(n) {
  GaussHyperbolicIntegration::new(n)
}

///|
pub impl QuadratureRule for GaussLegendreIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussLegendreIntegration with fn from_order(n) {
  GaussLegendreIntegration::new(n)
}

///|
pub impl QuadratureRule for GaussChebyshevIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussChebyshevIntegration with fn from_order(n) {
  GaussChebyshevIntegration::new(n)
}

///|
pub impl QuadratureRule for GaussChebyshev2ndIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussChebyshev2ndIntegration with fn from_order(n) {
  GaussChebyshev2ndIntegration::new(n)
}

///|
pub impl QuadratureRule for GaussGegenbauerIntegration with fn rule(self) {
  self.rule
}

///|
pub impl QuadratureRule for GaussGegenbauerIntegration with fn from_order(n) {
  GaussGegenbauerIntegration::new(n, 0.5)
}

///|
impl QuadratureRule with fn call(self, f) {
  self.rule().call(f)
}

///|
impl QuadratureRule with fn order(self) {
  self.rule().order()
}

///|
impl QuadratureRule with fn weights(self) {
  self.rule().weights()
}

///|
impl QuadratureRule with fn x(self) {
  self.rule().x()
}

///|
/// Product Gaussian quadrature over a rectangular tensor grid.
pub struct MultiDimGaussianIntegration {
  priv quadrature_weights : Array[Double]
  priv nodes : Array[Array[Double]]
}

///|
pub fn MultiDimGaussianIntegration::new(
  orders : ArrayView[@base.Size],
  gen_quad : (@base.Size) -> GaussianQuadrature raise @base.QlError,
) -> MultiDimGaussianIntegration raise @base.QlError {
  @base.ql_require(orders.length() > 0, "at least one dimension is required")
  let mut point_count = 1
  for order in orders {
    @base.ql_require(order > 0, "quadrature orders must be positive")
    point_count *= order
  }
  let dimension = orders.length()
  let spacing = Array::make(dimension, 1)
  for j in 1..<dimension {
    spacing[j] = spacing[j - 1] * orders[j - 1]
  }
  let nodes_by_order : Map[@base.Size, @linear_algebra.QlArray] = Map([])
  let weights_by_order : Map[@base.Size, @linear_algebra.QlArray] = Map([])
  for order in orders {
    if !nodes_by_order.contains(order) {
      let rule = gen_quad(order)
      nodes_by_order[order] = rule.x()
      weights_by_order[order] = rule.weights()
    }
  }
  let weights = Array::make(point_count, 1.0)
  let points = Array::makei(point_count, _ => Array::make(dimension, 0.0))
  for i in 0..<point_count {
    for j in 0..<dimension {
      let order = orders[j]
      let index = i / spacing[j] % order
      weights[i] *= weights_by_order[order][index]
      points[i][j] = nodes_by_order[order][index]
    }
  }
  { quadrature_weights: weights, nodes: points, }
}

///|
pub fn MultiDimGaussianIntegration::call(
  self : MultiDimGaussianIntegration,
  f : (Array[Double]) -> Double raise,
) -> Double raise {
  let mut sum = 0.0
  for i in 0..<self.nodes.length() {
    sum += self.quadrature_weights[i] * f(self.nodes[i].copy())
  }
  sum
}

///|
/// Returns a copy of the product weights, following K0033.
pub fn MultiDimGaussianIntegration::weights(
  self : MultiDimGaussianIntegration,
) -> Array[Double] {
  self.quadrature_weights.copy()
}

///|
/// Returns a deep copy of the nodes, following K0033.
pub fn MultiDimGaussianIntegration::x(
  self : MultiDimGaussianIntegration,
) -> Array[Array[Double]] {
  self.nodes.map(point => point.copy())
}

///|
/// Adaptive Integrator-compatible wrapper over a fixed Gaussian rule.
pub struct GaussianQuadratureIntegrator[I] {
  priv integration : I
  priv integrator_base : IntegratorBase
}

///|
pub fn[I : QuadratureRule] GaussianQuadratureIntegrator::new(
  n : @base.Size,
) -> GaussianQuadratureIntegrator[I] raise @base.QlError {
  {
    integration: I::from_order(n),
    integrator_base: IntegratorBase::new(@base.null(), n),
  }
}

///|
pub fn[I : QuadratureRule] GaussianQuadratureIntegrator::get_integration(
  self : GaussianQuadratureIntegrator[I],
) -> I {
  self.integration
}

///|
pub impl[I : QuadratureRule] Integrator for GaussianQuadratureIntegrator[I] with fn base(
  self,
) {
  self.integrator_base
}

///|
pub impl[I : QuadratureRule] Integrator for GaussianQuadratureIntegrator[I] with fn integrate(
  self,
  f,
  a,
  b,
) {
  let c1 = 0.5 * (b - a)
  let c2 = 0.5 * (a + b)
  c1 * self.integration.call(x => f(c1 * x + c2))
}

///|
/// Tabulated Gauss-Legendre quadrature for selected orders.
pub struct TabulatedGaussLegendre {
  priv mut rule_order : @base.Size
  priv mut abscissas : Array[Double]
  priv mut rule_weights : Array[Double]
}

///|
pub fn TabulatedGaussLegendre::new(
  order~ : @base.Size = 20,
) -> TabulatedGaussLegendre raise @base.QlError {
  let result = { rule_order: 0, abscissas: [], rule_weights: [], }
  result.set_order(order)
  result
}

///|
pub fn TabulatedGaussLegendre::set_order(
  self : TabulatedGaussLegendre,
  order : @base.Size,
) -> Unit raise @base.QlError {
  let (x, w) = match order {
    6 =>
      (
        [0.238619186083197, 0.661209386466265, 0.932469514203152],
        [0.467913934572691, 0.360761573048139, 0.171324492379170],
      )
    7 =>
      (
        [0.0, 0.405845151377397, 0.741531185599394, 0.949107912342759],
        [
          0.417959183673469, 0.381830050505119, 0.279705391489277, 0.129484966168870,
        ],
      )
    12 =>
      (
        [
          0.125233408511469, 0.367831498998180, 0.587317954286617, 0.769902674194305,
          0.904117256370475, 0.981560634246719,
        ],
        [
          0.249147045813403, 0.233492536538355, 0.203167426723066, 0.160078328543346,
          0.106939325995318, 0.047175336386512,
        ],
      )
    20 =>
      (
        [
          0.076526521133497, 0.227785851141645, 0.373706088715420, 0.510867001950827,
          0.636053680726515, 0.746331906460151, 0.839116971822219, 0.912234428251326,
          0.963971927277914, 0.993128599185095,
        ],
        [
          0.152753387130726, 0.149172986472604, 0.142096109318382, 0.131688638449177,
          0.118194531961518, 0.101930119817240, 0.083276741576704, 0.062672048334109,
          0.040601429800387, 0.017614007139152,
        ],
      )
    _ => return @base.ql_fail("order {order} not supported")
  }
  self.rule_order = order
  self.abscissas = x
  self.rule_weights = w
}

///|
pub fn TabulatedGaussLegendre::order(
  self : TabulatedGaussLegendre,
) -> @base.Size {
  self.rule_order
}

///|
pub fn TabulatedGaussLegendre::call(
  self : TabulatedGaussLegendre,
  f : (Double) -> Double raise,
) -> Double raise {
  let half_count = self.abscissas.length()
  let is_odd = self.rule_order % 2 != 0
  let start = if is_odd { 1 } else { 0 }
  let mut result = if is_odd {
    self.rule_weights[0] * f(self.abscissas[0])
  } else {
    0.0
  }
  for i in start..<half_count {
    result += self.rule_weights[i] * f(self.abscissas[i])
    result += self.rule_weights[i] * f(-self.abscissas[i])
  }
  result
}

///|
/// Legendre integration adapter type aliases from the C++ header.
pub type GaussLegendreIntegrator = GaussianQuadratureIntegrator[
  GaussLegendreIntegration,
]

///|
pub type GaussChebyshevIntegrator = GaussianQuadratureIntegrator[
  GaussChebyshevIntegration,
]

///|
pub type GaussChebyshev2ndIntegrator = GaussianQuadratureIntegrator[
  GaussChebyshev2ndIntegration,
]
