// Ported from QuantLib v1.44 ql/termstructures/yield/fittedbonddiscountcurve.hpp.
// Ported from QuantLib v1.44 ql/termstructures/yield/fittedbonddiscountcurve.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Allen Kuo
// Copyright (C) 2009 Ferdinando Ametrano
// Copyright (C) 2015 Andres Hernandez

///|
/// Evaluation state shared by the curve and its views.
priv struct FittedBondDiscountCurveState {
  priv yield_base_ : @yield.YieldTermStructureBase
  priv lazy_base : @observe.LazyObjectBase
  priv accuracy : Double
  priv max_evaluations : Int32
  priv simplex_lambda : Double
  priv max_stationary_state_iterations : Int32
  priv mut guess_solution : @linear_algebra.QlArray
  priv mut max_date_ : @time.Date
  priv number_of_bonds : Int32
}

///|
/// Protected curve view available to derived fitting methods.
pub struct FittedBondDiscountCurveView {
  priv state : FittedBondDiscountCurveState
  priv snapshot : FittingCurveSnapshot?
}

///|
priv struct FittingCurveSnapshot {
  term : @curvebase.TermStructureBase
  reference_date : Result[@time.Date, @base.QlError]
  settlement_days : Result[Int32, @base.QlError]
}

///|
pub fn FittedBondDiscountCurveView::dayCounter(self : Self) -> @time.DayCounter {
  @curvebase.TermStructure::day_counter(self)
}

///|
pub fn FittedBondDiscountCurveView::referenceDate(
  self : Self,
) -> @time.Date raise @base.QlError {
  @curvebase.TermStructure::reference_date(self)
}

///|
pub fn FittedBondDiscountCurveView::maxDate(self : Self) -> @time.Date {
  self.state.max_date_
}

///|
pub fn FittedBondDiscountCurveView::guessSolution(
  self : Self,
) -> @linear_algebra.QlArray {
  self.state.guess_solution.copy()
}

///|
pub fn FittedBondDiscountCurveView::numberOfBonds(self : Self) -> Int32 {
  self.state.number_of_bonds
}

///|
pub impl @observe.Observable for FittedBondDiscountCurveView with fn node(self) {
  @curvebase.TermStructure::base(self).node
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurveView with fn base(
  self,
) {
  match self.snapshot {
    Some(snapshot) => snapshot.term
    None => self.state.yield_base_.term_structure()
  }
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurveView with fn reference_date(
  self,
) {
  match self.snapshot {
    Some(snapshot) =>
      match snapshot.reference_date {
        Ok(date) => date
        Err(error) => raise error
      }
    None => @curvebase.TermStructure::base(self).reference_date(self)
  }
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurveView with fn settlement_days(
  self,
) {
  match self.snapshot {
    Some(snapshot) =>
      match snapshot.settlement_days {
        Ok(days) => days
        Err(error) => raise error
      }
    None => @curvebase.TermStructure::base(self).settlement_days()
  }
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurveView with fn max_date(
  self,
) {
  self.state.max_date_
}

///|
/// The helper retains a detached evaluator after calculation. Its active link
/// to the live fitting method is scoped to calculation.
priv struct FittedBondDiscountCurveProxy {
  priv state : FittedBondDiscountCurveState
  priv mut active_model : &FittingMethod?
}

///|
/// Shared state for derived fitting methods (K0016).
pub struct FittingMethodBase {
  priv mut constrain_at_zero_ : Bool
  priv mut curve_ : FittedBondDiscountCurveView?
  priv mut bond_helpers_ : Array[&@helpers.BondHelperBehavior]
  priv mut fitting_proxy_ : FittedBondDiscountCurveProxy?
  priv mut solution_ : @linear_algebra.QlArray
  priv mut guess_solution_ : @linear_algebra.QlArray
  priv mut cost_function_ : FittingCost?
  priv mut weights_ : @linear_algebra.QlArray
  priv l2_ : @linear_algebra.QlArray
  priv calculate_weights_ : Bool
  priv mut number_of_iterations_ : Int32
  priv mut cost_value_ : Double
  priv mut error_code_ : @optimization.Type
  priv mut optimization_method_ : &@optimization.OptimizationMethod?
  priv constraint_ : @optimization.Constraint
  priv min_cutoff_time_ : Double
  priv max_cutoff_time_ : Double
}

///|
/// Constructs the protected base of a fitting method.
pub fn FittingMethodBase::new(
  constrain_at_zero~ : Bool = true,
  weights~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  optimization_method? : &@optimization.OptimizationMethod,
  l2~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  min_cutoff_time~ : Double = 0.0,
  max_cutoff_time~ : Double = @base.QL_MAX_REAL,
  constraint~ : @optimization.Constraint = @optimization.NoConstraint::new(),
) -> Self {
  {
    constrain_at_zero_: constrain_at_zero,
    curve_: None,
    bond_helpers_: [],
    fitting_proxy_: None,
    solution_: @linear_algebra.QlArray::from_buffer([]),
    guess_solution_: @linear_algebra.QlArray::from_buffer([]),
    cost_function_: None,
    weights_: weights.copy(),
    l2_: l2.copy(),
    calculate_weights_: weights.is_empty(),
    number_of_iterations_: 0,
    cost_value_: @base.null(),
    error_code_: @optimization.Type::None,
    optimization_method_: optimization_method,
    constraint_: if constraint.empty() {
      @optimization.NoConstraint::new()
    } else {
      constraint
    },
    min_cutoff_time_: min_cutoff_time,
    max_cutoff_time_: max_cutoff_time,
  }
}

///|
/// Copies the base state for a derived implementation of `clone`.
pub fn FittingMethodBase::copy(self : Self) -> Self {
  {
    ..self,
    curve_: None,
    bond_helpers_: [],
    fitting_proxy_: None,
    cost_function_: None,
    solution_: self.solution_.copy(),
    guess_solution_: self.guess_solution_.copy(),
    weights_: self.weights_.copy(),
    l2_: self.l2_.copy(),
  }
}

///|
/// Protected reference to the curve that owns this fitting method.
pub fn FittingMethodBase::curve(self : Self) -> FittedBondDiscountCurveView? {
  self.curve_
}

///|
/// Protected setter for derived methods that choose their parameterization in init().
pub fn FittingMethodBase::set_constrain_at_zero(
  self : Self,
  constrain_at_zero : Bool,
) -> Unit {
  self.constrain_at_zero_ = constrain_at_zero
}

///|
/// Protected solution setter for derived methods.
pub fn FittingMethodBase::set_solution(
  self : Self,
  solution : @linear_algebra.QlArray,
) -> Unit {
  self.solution_ = solution.copy()
}

///|
/// Protected guess storage belonging to the fitting method.
pub fn FittingMethodBase::guess_solution(
  self : Self,
) -> @linear_algebra.QlArray {
  self.guess_solution_.copy()
}

///|
/// Protected setter for the fitting method's own guess storage.
pub fn FittingMethodBase::set_guess_solution(
  self : Self,
  guess : @linear_algebra.QlArray,
) -> Unit {
  self.guess_solution_ = guess.copy()
}

///|
/// Protected cost function initialized by `init_base`.
pub fn FittingMethodBase::cost_function(
  self : Self,
) -> &@optimization.CostFunction? {
  match self.cost_function_ {
    Some(cost) => Some(cost)
    None => None
  }
}

///|
/// A parametric bond discount curve fitting method.
/// `clone` must return independent fitting-method state for the new curve.
/// `init` and `discount_function` correspond to protected C++ virtual methods.
pub(open) trait FittingMethod {
  fn base(Self) -> FittingMethodBase
  fn size(Self) -> Int32
  fn clone(Self) -> &FittingMethod
  fn init(Self) -> Unit raise = _
  fn discount_function(Self, @linear_algebra.QlArray, Double) -> Double raise
}

///|
impl @observe.Observable for FittedBondDiscountCurveProxy with fn node(self) {
  self.state.yield_base_.term_structure().node
}

///|
impl @curvebase.TermStructure for FittedBondDiscountCurveProxy with fn base(
  self,
) {
  self.state.yield_base_.term_structure()
}

///|
impl @curvebase.TermStructure for FittedBondDiscountCurveProxy with fn max_date(
  self,
) {
  self.state.max_date_
}

///|
impl @curvebase.TermStructure for FittedBondDiscountCurveProxy with fn publish_self(
  self,
) {
  @yield.publish_yield_term_structure(self)
}

///|
impl @yield.YieldTermStructure for FittedBondDiscountCurveProxy with fn yield_base(
  self,
) {
  self.state.yield_base_
}

///|
impl @yield.YieldTermStructure for FittedBondDiscountCurveProxy with fn discount_impl(
  self,
  time,
) {
  @base.ql_wrap(() => {
    let fitting = match self.active_model {
      Some(fitting) => fitting
      None => @base.ql_fail("fitted discount curve is unavailable")
    }
    fitting.discount(fitting.base().solution_, time)
  })
}

///|
impl FittingMethod with fn init(self) {
  self.base().init_base(self)
}

///|
pub fn &FittingMethod::solution(
  self : &FittingMethod,
) -> @linear_algebra.QlArray {
  self.base().solution_.copy()
}

///|
pub fn &FittingMethod::numberOfIterations(self : &FittingMethod) -> Int32 {
  self.base().number_of_iterations_
}

///|
pub fn &FittingMethod::minimumCostValue(self : &FittingMethod) -> Double {
  self.base().cost_value_
}

///|
pub fn &FittingMethod::errorCode(self : &FittingMethod) -> @optimization.Type {
  self.base().error_code_
}

///|
pub fn &FittingMethod::constrainAtZero(self : &FittingMethod) -> Bool {
  self.base().constrain_at_zero_
}

///|
pub fn &FittingMethod::weights(
  self : &FittingMethod,
) -> @linear_algebra.QlArray {
  self.base().weights_.copy()
}

///|
pub fn &FittingMethod::l2(self : &FittingMethod) -> @linear_algebra.QlArray {
  self.base().l2_.copy()
}

///|
pub fn &FittingMethod::optimizationMethod(
  self : &FittingMethod,
) -> &@optimization.OptimizationMethod? {
  self.base().optimization_method_
}

///|
pub fn &FittingMethod::constraint(
  self : &FittingMethod,
) -> @optimization.Constraint {
  self.base().constraint_
}

///|
/// Each callback uses an independent receiver and coefficient buffer.
fn evaluate_discount_function(
  fitting : &FittingMethod,
  x : @linear_algebra.QlArray,
  time : Double,
) -> Double raise {
  let evaluation = fitting.clone()
  evaluation.base().curve_ = fitting.base().curve_
  evaluation.discount_function(x.copy(), time)
}

///|
/// Evaluates the discount function, with flat-forward extrapolation at cutoffs.
pub fn &FittingMethod::discount(
  self : &FittingMethod,
  x : @linear_algebra.QlArray,
  time : Double,
) -> Double raise {
  let base = self.base()
  let min_time = base.min_cutoff_time_
  let max_time = base.max_cutoff_time_
  let eval = fn(time : Double) raise {
    evaluate_discount_function(self, x, time)
  }
  if time < min_time {
    @math.exp(@math.ln(eval(min_time)) / min_time * time)
  } else if time > max_time {
    eval(max_time) *
    @math.exp(
      (@math.ln(eval(max_time + 1.0e-4)) - @math.ln(eval(max_time))) *
      1.0e4 *
      (time - max_time),
    )
  } else {
    eval(time)
  }
}

///|
/// Snapshot of the fit results (K0033). Its base method returns detached state.
pub struct FittingMethodResults {
  priv fitting : &FittingMethod
}

///|
pub impl FittingMethod for FittingMethodResults with fn base(self) {
  self.fitting.base().copy()
}

///|
pub impl FittingMethod for FittingMethodResults with fn size(self) {
  self.fitting.size()
}

///|
pub impl FittingMethod for FittingMethodResults with fn clone(self) {
  let cloned = self.fitting.clone()
  cloned.base().curve_ = self.fitting.base().curve_
  cloned
}

///|
pub impl FittingMethod for FittingMethodResults with fn init(_) {
  ()
}

///|
pub impl FittingMethod for FittingMethodResults with fn discount_function(
  self,
  x,
  time,
) raise {
  evaluate_discount_function(self.fitting, x, time)
}

///|

///|
pub fn FittingMethodResults::solution(self : Self) -> @linear_algebra.QlArray {
  self.fitting.solution()
}

///|
pub fn FittingMethodResults::numberOfIterations(self : Self) -> Int32 {
  self.fitting.numberOfIterations()
}

///|
pub fn FittingMethodResults::minimumCostValue(self : Self) -> Double {
  self.fitting.minimumCostValue()
}

///|
pub fn FittingMethodResults::errorCode(self : Self) -> @optimization.Type {
  self.fitting.errorCode()
}

///|
pub fn FittingMethodResults::constrainAtZero(self : Self) -> Bool {
  self.fitting.constrainAtZero()
}

///|
pub fn FittingMethodResults::weights(self : Self) -> @linear_algebra.QlArray {
  self.fitting.weights()
}

///|
pub fn FittingMethodResults::l2(self : Self) -> @linear_algebra.QlArray {
  self.fitting.l2()
}

///|
pub fn FittingMethodResults::optimizationMethod(
  self : Self,
) -> &@optimization.OptimizationMethod? {
  self.fitting.optimizationMethod()
}

///|
pub fn FittingMethodResults::constraint(
  self : Self,
) -> @optimization.Constraint {
  self.fitting.constraint()
}

///|
pub fn FittingMethodResults::discount(
  self : Self,
  x : @linear_algebra.QlArray,
  time : Double,
) -> Double raise {
  self.fitting.discount(x, time)
}

///|
fn FittingMethodBase::attached_curve(
  self : Self,
) -> FittedBondDiscountCurveView raise @base.QlError {
  match self.curve_ {
    Some(curve) => curve
    None => @base.ql_fail("fitting method is not attached to a curve")
  }
}

///|
/// Protected base implementation for fitting methods that override `init`.
pub fn FittingMethodBase::init_base(
  self : Self,
  fitting : &FittingMethod,
) -> Unit raise @base.QlError {
  let curve = self.attached_curve()
  let state = curve.state
  if state.max_evaluations == 0 {
    return
  }
  let helpers = self.bond_helpers_
  let proxy = match self.fitting_proxy_ {
    Some(proxy) => proxy
    None => @base.ql_fail("fitting method has no curve discount view")
  }
  // Helpers are linked to the owning curve in perform_calculations before
  // initialization. Their bond pricing engine therefore re-enters the same
  // lazy curve and observes quote changes on the next query.
  let bond_count = helpers.length()
  if self.calculate_weights_ && self.weights_.is_empty() {
    self.weights_ = @linear_algebra.QlArray::new(bond_count)
  }
  @base.ql_require(
    self.weights_.length() == bond_count,
    "Given weights do not cover all boostrapping helpers",
  )
  if self.calculate_weights_ {
    let day_counter = state.yield_base_.term_structure().day_counter()
    let weights = self.weights_.copy()
    let mut squared_sum = 0.0
    for index, helper in helpers {
      let helper_base = @helpers.BondHelperBehavior::bond_helper_base(helper)
      let bond = helper_base.bond_
      let amount = @termstructures.BootstrapHelper::quote(helper).get().value()
      let price = @bonds.BondPrice::new(amount, helper_base.price_type_)
      let settlement = bond.settlement_date()
      let yield_rate = @bonds.BondFunctions::yield_rate(
        bond,
        price,
        day_counter,
        @curvebase.Compounded,
        @time.Annual,
        settlement_date=settlement,
      )
      let duration = @bonds.BondFunctions::duration_with_rate(
        bond,
        yield_rate,
        day_counter,
        @curvebase.Compounded,
        @time.Annual,
        duration_type=@core.Modified,
        settlement_date=settlement,
      )
      let weight = 1.0 / duration
      weights[index] = weight
      squared_sum += weight * weight
    }
    weights.div_scalar_assign(squared_sum.sqrt())
    self.weights_ = weights
  }
  if !self.l2_.is_empty() {
    @base.ql_require(
      self.l2_.length() == fitting.size(),
      "Given penalty factors do not cover all parameters",
    )
    @base.ql_require(
      !state.guess_solution.is_empty(),
      "L2 penalty requires a guess",
    )
  }
  self.cost_function_ = Some({
    proxy,
    helpers,
    weights: self.weights_.copy(),
    l2: self.l2_.copy(),
    initial_guess: state.guess_solution.copy(),
  })
}

///|
fn FittingMethodBase::fit(self : Self, fitting : &FittingMethod) -> Unit raise {
  let curve = self.attached_curve()
  let state = curve.state
  let guess = state.guess_solution
  if state.max_evaluations == 0 {
    @base.ql_require(
      guess.length() == fitting.size(),
      "wrong number of parameters",
    )
    self.solution_ = guess.copy()
    self.number_of_iterations_ = 0
    self.cost_value_ = @base.null()
    self.error_code_ = @optimization.Type::None
    return
  }
  let cost = match self.cost_function_ {
    Some(cost) => cost
    None => @base.ql_fail("fitting method must initialize the fitting cost")
  }
  let x = if guess.is_empty() {
    @linear_algebra.QlArray::new(fitting.size())
  } else {
    @base.ql_require(guess.length() == fitting.size(), "wrong size for guess")
    guess
  }
  let optimization : &@optimization.OptimizationMethod = match
    self.optimization_method_ {
    Some(optimization) => optimization
    None => @optimization.Simplex::new(state.simplex_lambda)
  }
  let problem = @optimization.Problem::new(
    cost,
    self.constraint_,
    initial_value=x,
  )
  let accuracy = state.accuracy
  let end_criteria = @optimization.EndCriteria::new(
    state.max_evaluations,
    state.max_stationary_state_iterations,
    accuracy,
    accuracy,
    accuracy,
  )
  let previous_solution = self.solution_
  self.error_code_ = optimization.minimize(problem, end_criteria) catch {
    error => {
      self.solution_ = previous_solution
      raise error
    }
  }
  self.solution_ = problem.current_value()
  self.number_of_iterations_ = problem.function_evaluation()
  self.cost_value_ = problem.function_value()
  state.guess_solution = self.solution_.copy()
}

///|
priv struct FittingCost {
  proxy : FittedBondDiscountCurveProxy
  helpers : Array[&@helpers.BondHelperBehavior]
  weights : @linear_algebra.QlArray
  l2 : @linear_algebra.QlArray
  initial_guess : @linear_algebra.QlArray
}

///|
impl @optimization.CostFunction for FittingCost with fn values(self, x) {
  let fitting = match self.proxy.active_model {
    Some(fitting) => fitting
    None => @base.ql_fail("fitting cost is only available during calculation")
  }
  fitting.base().solution_ = x.copy()
  let bond_count = self.helpers.length()
  let penalty_count = self.l2.length()
  let values = @linear_algebra.QlArray::new(bond_count + penalty_count)
  for index, helper in self.helpers {
    let error = self.weights[index] *
      @termstructures.BootstrapHelper::quote_error(helper)
    values[index] = error * error
  }
  for index in 0..<penalty_count {
    let error = x[index] - self.initial_guess[index]
    values[bond_count + index] = self.l2[index] * error * error
  }
  values
}

///|
impl @optimization.CostFunction for FittingCost with fn value(self, x) {
  let mut total = 0.0
  for value in @optimization.CostFunction::values(self, x).iter() {
    total += value
  }
  total
}

///|
/// Discount curve fitted to bond prices or evaluated from supplied parameters.
pub struct FittedBondDiscountCurve {
  priv state : FittedBondDiscountCurveState
  priv bond_helpers : Array[&@helpers.BondHelperBehavior]
  priv fitting_method : &FittingMethod
  priv discount_proxy : FittedBondDiscountCurveProxy
}

///|
pub fn FittedBondDiscountCurve::new(
  reference_date : @time.Date,
  bond_helpers : Array[&@helpers.BondHelperBehavior],
  day_counter : @time.DayCounter,
  fitting_method : &FittingMethod,
  accuracy~ : Double = 1.0e-10,
  max_evaluations~ : Int32 = 10000,
  guess~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  simplex_lambda~ : Double = 1.0,
  max_stationary_state_iterations~ : Int32 = 100,
) -> Self raise @base.QlError {
  make_curve(
    @yield.YieldTermStructureBase::with_reference_date(
      reference_date,
      day_counter~,
    ),
    bond_helpers,
    fitting_method,
    accuracy,
    max_evaluations,
    guess,
    simplex_lambda,
    max_stationary_state_iterations,
    @base.null(),
  )
}

///|
pub fn FittedBondDiscountCurve::with_settlement_days(
  settlement_days : Int32,
  calendar : @time.Calendar,
  bond_helpers : Array[&@helpers.BondHelperBehavior],
  day_counter : @time.DayCounter,
  fitting_method : &FittingMethod,
  accuracy~ : Double = 1.0e-10,
  max_evaluations~ : Int32 = 10000,
  guess~ : @linear_algebra.QlArray = @linear_algebra.QlArray::from_buffer([]),
  simplex_lambda~ : Double = 1.0,
  max_stationary_state_iterations~ : Int32 = 100,
) -> Self raise @base.QlError {
  make_curve(
    @yield.YieldTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
    ),
    bond_helpers,
    fitting_method,
    accuracy,
    max_evaluations,
    guess,
    simplex_lambda,
    max_stationary_state_iterations,
    @base.null(),
  )
}

///|
pub fn FittedBondDiscountCurve::with_parameters(
  reference_date : @time.Date,
  fitting_method : &FittingMethod,
  parameters : @linear_algebra.QlArray,
  max_date : @time.Date,
  day_counter : @time.DayCounter,
) -> Self raise @base.QlError {
  make_curve(
    @yield.YieldTermStructureBase::with_reference_date(
      reference_date,
      day_counter~,
    ),
    [],
    fitting_method,
    1.0e-10,
    0,
    parameters,
    1.0,
    100,
    max_date,
  )
}

///|
pub fn FittedBondDiscountCurve::with_settlement_days_parameters(
  settlement_days : Int32,
  calendar : @time.Calendar,
  fitting_method : &FittingMethod,
  parameters : @linear_algebra.QlArray,
  max_date : @time.Date,
  day_counter : @time.DayCounter,
) -> Self raise @base.QlError {
  make_curve(
    @yield.YieldTermStructureBase::with_settlement_days(
      settlement_days,
      calendar,
      day_counter~,
    ),
    [],
    fitting_method,
    1.0e-10,
    0,
    parameters,
    1.0,
    100,
    max_date,
  )
}

///|
fn make_curve(
  yield_base : @yield.YieldTermStructureBase,
  bond_helpers : Array[&@helpers.BondHelperBehavior],
  fitting_method : &FittingMethod,
  accuracy : Double,
  max_evaluations : Int32,
  guess : @linear_algebra.QlArray,
  simplex_lambda : Double,
  max_stationary_state_iterations : Int32,
  max_date : @time.Date,
) -> FittedBondDiscountCurve raise @base.QlError {
  let term = yield_base.term_structure()
  let lazy_base = @observe.LazyObjectBase::new()
  let lazy_node = lazy_base.node()
  for helper in bond_helpers {
    lazy_node.register_with(@observe.Observable::node(helper))
  }
  if term.moving {
    lazy_node.register_with(@observe.Settings::node())
  }
  term.node.register_with(lazy_node)
  let state = FittedBondDiscountCurveState::{
    yield_base_: yield_base,
    lazy_base,
    accuracy,
    max_evaluations,
    simplex_lambda,
    max_stationary_state_iterations,
    guess_solution: guess.copy(),
    max_date_: max_date,
    number_of_bonds: bond_helpers.length(),
  }
  let fitting_method = fitting_method.clone()
  let view = FittedBondDiscountCurveView::{ state, snapshot: None, }
  let fitting_base = fitting_method.base()
  fitting_base.curve_ = Some(view)
  fitting_base.bond_helpers_ = bond_helpers.copy()
  let discount_proxy = FittedBondDiscountCurveProxy::{
    state,
    active_model: None,
  }
  fitting_base.fitting_proxy_ = Some(discount_proxy)
  let curve = {
    state,
    bond_helpers: bond_helpers.copy(),
    fitting_method,
    discount_proxy,
  }
  curve
}

///|
pub fn FittedBondDiscountCurve::numberOfBonds(self : Self) -> Int32 {
  self.bond_helpers.length()
}

///|
pub fn FittedBondDiscountCurve::maxDate(self : Self) -> @time.Date raise {
  @observe.LazyObjectBehavior::calculate(self)
  self.state.max_date_
}

///|
pub fn FittedBondDiscountCurve::fitResults(
  self : Self,
) -> FittingMethodResults raise {
  @observe.LazyObjectBehavior::calculate(self)
  let fitting = self.fitting_method.clone()
  let original_term = self.state.yield_base_.term_structure()
  let reference_date = Ok(@curvebase.TermStructure::reference_date(self)) catch {
    error => Err(error)
  }
  let settlement_days = Ok(original_term.settlement_days()) catch {
    error => Err(error)
  }
  let term = @curvebase.TermStructureBase::with_reference_date(
    reference_date.unwrap_or(@base.null()),
    calendar=original_term.calendar(),
    day_counter=original_term.day_counter(),
  )
  term.enable_extrapolation(enabled=original_term.allows_extrapolation())
  // The evaluator can inspect the fitted curve's context. Callers extracting
  // base state through the result still receive a detached copy.
  fitting.base().curve_ = Some({
    state: { ..self.state, guess_solution: self.state.guess_solution.copy(), },
    snapshot: Some({ term, reference_date, settlement_days, }),
  })
  { fitting, }
}

///|
pub fn FittedBondDiscountCurve::resetGuess(
  self : Self,
  guess : @linear_algebra.QlArray,
) -> Unit raise @base.QlError {
  @base.ql_require(
    guess.is_empty() || guess.length() == self.fitting_method.size(),
    "guess is of wrong size",
  )
  self.state.guess_solution = guess.copy()
  self.update()
}

///|
pub fn FittedBondDiscountCurve::update(self : Self) -> Unit {
  self.state.yield_base_.term_structure().update()
  self.state.lazy_base.update()
}

///|
pub impl @observe.Observable for FittedBondDiscountCurve with fn node(self) {
  self.state.yield_base_.term_structure().node
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurve with fn base(self) {
  self.state.yield_base_.term_structure()
}

///|
/// The common max-date slot has no error effect (K0054).
/// `maxDate` and the raising `max_time` slot propagate fit failures.
pub impl @curvebase.TermStructure for FittedBondDiscountCurve with fn max_date(
  self,
) {
  self.maxDate() catch {
    _ => self.state.max_date_
  }
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurve with fn max_time(
  self,
) {
  // General callback errors cross into the QlError trait slot (K0057).
  let date = @base.ql_wrap(() => self.maxDate())
  @curvebase.TermStructure::time_from_reference(self, date)
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurve with fn update(
  self,
) {
  self.update()
}

///|
pub impl @curvebase.TermStructure for FittedBondDiscountCurve with fn publish_self(
  self,
) {
  @yield.publish_yield_term_structure(self)
}

///|
pub impl @yield.YieldTermStructure for FittedBondDiscountCurve with fn yield_base(
  self,
) {
  self.state.yield_base_
}

///|
pub impl @yield.YieldTermStructure for FittedBondDiscountCurve with fn discount_impl(
  self,
  time,
) {
  // General callback errors cross into the QlError trait slot (K0057).
  @base.ql_wrap(() => {
    @observe.LazyObjectBehavior::calculate(self)
    self.fitting_method.discount(self.fitting_method.base().solution_, time)
  })
}

///|
pub impl @yield.YieldTermStructure for FittedBondDiscountCurve with fn update(
  self,
) {
  self.update()
}

///|
pub extend FittedBondDiscountCurve with @yield.YieldTermStructure::{
  discount,
  discount_time,
}

///|
pub impl @observe.LazyObjectBehavior for FittedBondDiscountCurve with fn base(
  self,
) {
  self.state.lazy_base
}

///|
pub impl @observe.LazyObjectBehavior for FittedBondDiscountCurve with fn update(
  self,
) {
  self.update()
}

///|
pub impl @observe.LazyObjectBehavior for FittedBondDiscountCurve with fn perform_calculations(
  self,
) {
  let state = self.state
  let helpers = self.bond_helpers
  if state.max_evaluations != 0 {
    @base.ql_require(!helpers.is_empty(), "no bond helpers given")
  } else {
    @base.ql_require(
      !@base.is_null(state.max_date_) || !helpers.is_empty(),
      "no bond helpers or max date given",
    )
  }
  let fitting = self.fitting_method
  self.discount_proxy.active_model = Some(fitting)
  defer {
    self.discount_proxy.active_model = None
  }
  if !helpers.is_empty() {
    state.max_date_ = @time.Date::min_date()
    let reference_date = @curvebase.TermStructure::reference_date(self)
    for index, helper in helpers {
      let bond = @helpers.BondHelperBehavior::bond_helper_base(helper).bond_
      let quote = @termstructures.BootstrapHelper::quote(helper).get()
      let ordinal = Show::to_string(@base.ordinal(index + 1))
      if !quote.is_valid() {
        let maturity = bond.maturity_date()
        @base.ql_require(
          false,
          "\{ordinal} bond (maturity: \{maturity}) has an invalid price quote",
        )
      }
      let settlement = bond.settlement_date()
      @base.ql_require(
        settlement >= reference_date,
        "\{ordinal} bond settlemente date (\{settlement}) before curve reference date (\{reference_date})",
      )
      if !@bonds.BondFunctions::isTradable(bond, settlement_date=settlement) {
        let maturity = bond.maturity_date()
        @base.ql_require(
          false,
          "\{ordinal} bond non tradable at \{settlement} settlement date (maturity being \{maturity})",
        )
      }
      let pillar = @termstructures.BootstrapHelper::pillar_date(helper)
      if pillar > state.max_date_ {
        state.max_date_ = pillar
      }
      @termstructures.BootstrapHelper::set_term_structure(helper, Some(self))
    }
  }
  fitting.init()
  fitting.base().fit(fitting)
}
