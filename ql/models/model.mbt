// Ported from QuantLib v1.44 ql/models/model.hpp.
// Ported from QuantLib v1.44 ql/models/model.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2001, 2002, 2003 Sadruddin Rejeb
// Copyright (C) 2005, 2007 StatPro Italia srl
// Copyright (C) 2013, 2015 Peter Caspers

///|
/// Base class for analytically tractable models.
pub(open) trait AffineModel: @observe.Observable {
  // K0053: analyticcapfloorengine.cpp:43-44 dynamic_pointer_cast from AffineModel.
  fn as_term_structure_consistent_model(Self) -> &TermStructureConsistentModel? = _
  fn discount(Self, Double) -> Double raise
  fn discount_bond(Self, Double, Double, @linear_algebra.QlArray) -> Double raise
  fn discount_bond_option(Self, @valuation.OptionType, Double, Double, Double) -> Double raise
  fn discount_bond_option_with_start(
    Self,
    @valuation.OptionType,
    Double,
    Double,
    Double,
    Double,
  ) -> Double raise = _
}

///|
impl AffineModel with fn as_term_structure_consistent_model(_) {
  None
}

///|
/// The five-argument C++ overload defaults to the four-argument overload.
impl AffineModel with fn discount_bond_option_with_start(
  self,
  option_type,
  strike,
  maturity,
  _bond_start,
  bond_maturity,
) {
  AffineModel::discount_bond_option(
    self, option_type, strike, maturity, bond_maturity,
  )
}

///|
/// Stores the yield curve used by a term-structure-consistent model.
pub struct TermStructureConsistentModelBase {
  priv node : @observe.Node
  priv term_structure : @observe.Handle[&@yield.YieldTermStructure]
}

///|
pub fn TermStructureConsistentModelBase::new(
  term_structure : @observe.Handle[&@yield.YieldTermStructure],
) -> TermStructureConsistentModelBase {
  { node: @observe.Node::new(), term_structure, }
}

///|
pub fn TermStructureConsistentModelBase::term_structure(
  self : TermStructureConsistentModelBase,
) -> @observe.Handle[&@yield.YieldTermStructure] {
  self.term_structure
}

///|
pub fn TermStructureConsistentModelBase::node(
  self : TermStructureConsistentModelBase,
) -> @observe.Node {
  self.node
}

///|
/// A model base whose discount bonds are consistent with a yield curve.
pub(open) trait TermStructureConsistentModel: @observe.Observable {
  fn term_structure_base(Self) -> TermStructureConsistentModelBase
  fn node(Self) -> @observe.Node = _
  fn term_structure(Self) -> @observe.Handle[&@yield.YieldTermStructure] = _
}

///|
impl TermStructureConsistentModel with fn node(self) {
  self.term_structure_base().node()
}

///|
impl TermStructureConsistentModel with fn term_structure(self) {
  self.term_structure_base().term_structure()
}

///|
/// Shared protected state for calibrated models.
pub struct CalibratedModelBase {
  priv node : @observe.Node
  priv mut arguments : Array[Parameter]
  priv mut constraint : @optimization.Constraint
  priv mut end_criteria : @optimization.Type
  priv mut problem_values : @linear_algebra.QlArray
  priv mut function_evaluation : Int32
}

///|
/// Initializes the parameter slots and their combined constraint.
pub fn CalibratedModelBase::new(n_arguments : Int32) -> CalibratedModelBase {
  let arguments = Array::make(n_arguments, 0).map(_ => Parameter::new())
  {
    node: @observe.Node::new(),
    arguments,
    constraint: @optimization.Constraint::new(implementation=PrivateConstraint::{
      arguments,
    }),
    end_criteria: @optimization.None,
    problem_values: @linear_algebra.QlArray::from_iter([].iter()),
    function_evaluation: 0,
  }
}

///|
/// Accesses the parameter slots protected in the C++ base class.
pub fn CalibratedModelBase::arguments(
  self : CalibratedModelBase,
) -> Array[Parameter] {
  self.arguments.copy()
}

///|
/// Replaces the protected parameter slots used by derived model constructors.
pub fn CalibratedModelBase::set_arguments(
  self : CalibratedModelBase,
  arguments : Array[Parameter],
) -> Unit {
  self.arguments = arguments.copy()
  self.constraint = @optimization.Constraint::new(implementation=PrivateConstraint::{
    arguments: self.arguments,
  })
}

///|
/// Returns the model's observable node.
pub fn CalibratedModelBase::node(self : CalibratedModelBase) -> @observe.Node {
  self.node
}

///|
/// Constraint imposed by each model parameter. Protected in C++.
pub fn CalibratedModelBase::constraint(
  self : CalibratedModelBase,
) -> @optimization.Constraint {
  self.constraint
}

///|
/// Stores the stopping condition. Protected in C++.
pub fn CalibratedModelBase::set_end_criteria(
  self : CalibratedModelBase,
  criteria : @optimization.Type,
) -> Unit {
  self.end_criteria = criteria
}

///|
/// Stores the residuals from the last calibration. Protected in C++.
pub fn CalibratedModelBase::set_problem_values(
  self : CalibratedModelBase,
  values : @linear_algebra.QlArray,
) -> Unit {
  self.problem_values = values.copy()
}

///|
/// Stores the evaluation count from the last calibration. Protected in C++.
pub fn CalibratedModelBase::set_function_evaluation(
  self : CalibratedModelBase,
  count : Int32,
) -> Unit {
  self.function_evaluation = count
}

///|
/// PrivateConstraint composes the constraints of the individual parameters.
priv struct PrivateConstraint {
  arguments : Array[Parameter]
}

///|
impl @optimization.ConstraintImpl for PrivateConstraint with fn is_satisfied(
  self,
  params,
) {
  let mut offset = 0
  for argument in self.arguments {
    let size = argument.size()
    let partial = @linear_algebra.QlArray::new(size)
    for j in 0..<size {
      partial[j] = params[offset + j]
    }
    if !argument.test_params(partial) {
      return false
    }
    offset += size
  }
  true
}

///|
impl @optimization.ConstraintImpl for PrivateConstraint with fn upper_bound(
  self,
  params,
) {
  let total_size = self.arguments.fold(init=0, (total, argument) => {
    total + argument.size()
  })
  let result = @linear_algebra.QlArray::new(total_size)
  let mut offset = 0
  for argument in self.arguments {
    let size = argument.size()
    let partial = @linear_algebra.QlArray::new(size)
    for j in 0..<size {
      partial[j] = params[offset + j]
    }
    let bound = argument.constraint().upper_bound(partial)
    for j in 0..<size {
      result[offset + j] = bound[j]
    }
    offset += size
  }
  result
}

///|
impl @optimization.ConstraintImpl for PrivateConstraint with fn lower_bound(
  self,
  params,
) {
  let total_size = self.arguments.fold(init=0, (total, argument) => {
    total + argument.size()
  })
  let result = @linear_algebra.QlArray::new(total_size)
  let mut offset = 0
  for argument in self.arguments {
    let size = argument.size()
    let partial = @linear_algebra.QlArray::new(size)
    for j in 0..<size {
      partial[j] = params[offset + j]
    }
    let bound = argument.constraint().lower_bound(partial)
    for j in 0..<size {
      result[offset + j] = bound[j]
    }
    offset += size
  }
  result
}

///|
/// Implements the weighted residuals minimized during model calibration.
priv struct CalibrationFunction {
  model : &CalibratedModel
  instruments : ArrayView[&CalibrationHelper]
  weights : Array[Double]
  projection : @optimization.ProjectionBase
}

///|
impl @optimization.CostFunction for CalibrationFunction with fn value(
  self,
  params,
) raise {
  CalibratedModel::set_params(
    self.model,
    @optimization.Projection::include(self.projection, params),
  )
  let mut value = 0.0
  for i in 0..<self.instruments.length() {
    let difference = self.instruments[i].calibration_error()
    value += difference * difference * self.weights[i]
  }
  value.sqrt()
}

///|
impl @optimization.CostFunction for CalibrationFunction with fn values(
  self,
  params,
) raise {
  CalibratedModel::set_params(
    self.model,
    @optimization.Projection::include(self.projection, params),
  )
  let values = @linear_algebra.QlArray::new(self.instruments.length())
  for i in 0..<self.instruments.length() {
    values[i] = self.instruments[i].calibration_error() * self.weights[i].sqrt()
  }
  values
}

///|
impl @optimization.CostFunction for CalibrationFunction with fn finite_difference_epsilon(
  _self,
) {
  1.0e-6
}

///|
/// Abstract calibrated model. Implementations supply their shared base state.
pub(open) trait CalibratedModel: @observe.Observable {
  fn calibrated_model_base(Self) -> CalibratedModelBase
  fn node(Self) -> @observe.Node = _
  fn generate_arguments(Self) -> Unit = _
  fn update(Self) -> Unit = _
  fn calibrate(
    Self,
    ArrayView[&CalibrationHelper],
    &@optimization.OptimizationMethod,
    @optimization.EndCriteria,
    additional_constraint? : @optimization.Constraint,
    weights? : Array[Double],
    fix_parameters? : ArrayView[Bool],
  ) -> Unit raise = _
  fn value(Self, @linear_algebra.QlArray, ArrayView[&CalibrationHelper]) -> Double raise = _
  fn constraint(Self) -> @optimization.Constraint = _
  fn end_criteria(Self) -> @optimization.Type = _
  fn problem_values(Self) -> @linear_algebra.QlArray = _
  fn params(Self) -> @linear_algebra.QlArray = _
  fn set_params(Self, @linear_algebra.QlArray) -> Unit raise = _
  fn function_evaluation(Self) -> Int32 = _
}

///|
impl CalibratedModel with fn node(self) {
  self.calibrated_model_base().node()
}

///|
impl CalibratedModel with fn generate_arguments(_self) {
  ()
}

///|
impl CalibratedModel with fn update(self) {
  self.generate_arguments()
  self.calibrated_model_base().node().touch()
}

///|
impl CalibratedModel with fn constraint(self) {
  self.calibrated_model_base().constraint()
}

///|
impl CalibratedModel with fn end_criteria(self) {
  self.calibrated_model_base().end_criteria
}

///|
impl CalibratedModel with fn problem_values(self) {
  self.calibrated_model_base().problem_values.copy()
}

///|
impl CalibratedModel with fn params(self) {
  let arguments = self.calibrated_model_base().arguments()
  let mut size = 0
  for argument in arguments {
    size += argument.size()
  }
  let params = @linear_algebra.QlArray::from_iter(Array::make(size, 0.0).iter())
  let mut offset = 0
  for argument in arguments {
    let argument_params = argument.params()
    for j in 0..<argument.size() {
      params[offset] = argument_params[j]
      offset += 1
    }
  }
  params
}

///|
impl CalibratedModel with fn set_params(self, params) raise {
  let arguments = self.calibrated_model_base().arguments()
  let mut offset = 0
  for argument in arguments {
    for j in 0..<argument.size() {
      @base.ql_require(offset < params.length(), "parameter array too small")
      argument.set_param(j, params[offset])
      offset += 1
    }
  }
  @base.ql_require(offset == params.length(), "parameter array too big!")
  self.generate_arguments()
  self.calibrated_model_base().node().touch()
}

///|
impl CalibratedModel with fn function_evaluation(self) {
  self.calibrated_model_base().function_evaluation
}

///|
impl CalibratedModel with fn value(self, params, instruments) raise {
  let weights = Array::make(instruments.length(), 1.0)
  let projection = @optimization.ProjectionBase::new(params)
  let function = CalibrationFunction::{
    model: self,
    instruments,
    weights,
    projection,
  }
  @optimization.CostFunction::value(function, params)
}

///|
impl CalibratedModel with fn calibrate(
  self,
  instruments,
  method,
  end_criteria,
  additional_constraint~ = @optimization.NoConstraint::new(),
  weights~ = [],
  fix_parameters~ = [],
) raise {
  @base.ql_require(!instruments.is_empty(), "no instruments provided")
  let model_constraint = self.constraint()
  let constraint = if additional_constraint.empty() {
    model_constraint
  } else {
    @optimization.CompositeConstraint::new(
      model_constraint, additional_constraint,
    )
  }
  @base.ql_require(
    weights.is_empty() || weights.length() == instruments.length(),
    "mismatch between number of instruments and weights",
  )
  let weights = if weights.is_empty() {
    Array::make(instruments.length(), 1.0)
  } else {
    weights
  }
  let params = self.params()
  @base.ql_require(
    fix_parameters.is_empty() || fix_parameters.length() == params.length(),
    "mismatch between number of parameters and fixed-parameter specs",
  )
  let fix_parameters = if fix_parameters.is_empty() {
    Array::make(params.length(), false)
  } else {
    fix_parameters.to_owned()
  }
  let projection = @optimization.ProjectionBase::new(
    params,
    fix_parameters=fix_parameters.exact_view(),
  )
  let function = CalibrationFunction::{
    model: self,
    instruments,
    weights,
    projection,
  }
  let projected_constraint = @optimization.ProjectedConstraint::with_projection(
    constraint, projection,
  )
  let problem = @optimization.Problem::new(
    function,
    projected_constraint,
    initial_value=@optimization.Projection::project(projection, params),
  )
  let result = @optimization.OptimizationMethod::minimize(
    method, problem, end_criteria,
  )
  let current_value = problem.current_value()
  self.set_params(@optimization.Projection::include(projection, current_value))
  self.calibrated_model_base().set_end_criteria(result)
  self.calibrated_model_base().set_problem_values(problem.values(current_value))
  self
  .calibrated_model_base()
  .set_function_evaluation(problem.function_evaluation())
  self.calibrated_model_base().node().touch()
}

///|
/// Short-rate models provide a tree for the requested time grid.
pub(open) trait ShortRateModel: CalibratedModel {
  fn tree(Self, @lattice.TimeGrid) -> &@lattice.Lattice raise
  // Mirrors the dynamic_pointer_cast in treeswapengine.cpp:50-58 (K0053).
  fn as_term_structure_consistent_model(Self) -> &TermStructureConsistentModel? = _
}

///|
/// Short-rate models are not necessarily term-structure-consistent.
impl ShortRateModel with fn as_term_structure_consistent_model(_) {
  None
}
