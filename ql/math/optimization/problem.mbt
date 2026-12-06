// Ported from QuantLib v1.44 ql/math/optimization/problem.hpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2007 Ferdinando Ametrano
// Copyright (C) 2007 François du Vignaud
// Copyright (C) 2001, 2002, 2003 Nicolas Di Césaré

///|
pub struct Problem {
  priv cost_function : &CostFunction
  priv constraint : Constraint
  priv mut current_value : @linear_algebra.QlArray
  priv mut function_value : Double
  priv mut squared_norm : Double
  priv mut function_evaluation : Int32
  priv mut gradient_evaluation : Int32
}

///|
pub fn Problem::new(
  cost_function : &CostFunction,
  constraint : Constraint,
  initial_value? : @linear_algebra.QlArray,
) -> Problem raise @base.QlError {
  @base.ql_require(!constraint.empty(), "empty constraint given")
  let current_value = match initial_value {
    Some(value) => value.copy()
    None => @linear_algebra.QlArray::new(0)
  }
  {
    cost_function,
    constraint,
    current_value,
    function_value: @base.null(),
    squared_norm: @base.null(),
    function_evaluation: 0,
    gradient_evaluation: 0,
  }
}

///|
pub fn Problem::reset(self : Problem) -> Unit {
  self.function_evaluation = 0
  self.gradient_evaluation = 0
  self.function_value = @base.null()
  self.squared_norm = @base.null()
}

///|
pub fn Problem::value(
  self : Problem,
  x : @linear_algebra.QlArray,
) -> Double raise {
  self.function_evaluation += 1
  self.cost_function.value(x)
}

///|
pub fn Problem::values(
  self : Problem,
  x : @linear_algebra.QlArray,
) -> @linear_algebra.QlArray raise {
  self.function_evaluation += 1
  self.cost_function.values(x).copy()
}

///|
/// C++: void gradient(Array& grad_f, const Array& x).
pub fn Problem::gradient(
  self : Problem,
  x : @linear_algebra.QlArray,
) -> Array[Double] raise {
  self.gradient_evaluation += 1
  let gradient = @linear_algebra.QlArray::new(x.length())
  self.cost_function.gradient(gradient, x)
  Array::from_iter(gradient.iter())
}

///|
/// C++: Real valueAndGradient(Array& grad_f, const Array& x).
pub fn Problem::value_and_gradient(
  self : Problem,
  x : @linear_algebra.QlArray,
) -> (Double, Array[Double]) raise {
  self.function_evaluation += 1
  self.gradient_evaluation += 1
  let gradient = @linear_algebra.QlArray::new(x.length())
  let value = self.cost_function.value_and_gradient(gradient, x)
  (value, Array::from_iter(gradient.iter()))
}

///|
/// Returns the immutable constraint handle, whose bound queries return copies (K0033).
pub fn Problem::constraint(self : Problem) -> Constraint {
  self.constraint
}

///|
/// Read-only view for C++ CostFunction& costFunction() const.
/// Residual arrays are copied at the boundary because C++ returns them by value (K0033).
pub fn Problem::cost_function(self : Problem) -> CostFunctionView {
  CostFunctionView::{ inner: self.cost_function, }
}

///|
/// Residual arrays returned through this view are independent snapshots (K0033).
pub struct CostFunctionView {
  priv inner : &CostFunction
}

///|
pub impl CostFunction for CostFunctionView with fn value(self, x) {
  self.inner.value(x)
}

///|
pub impl CostFunction for CostFunctionView with fn values(self, x) {
  self.inner.values(x).copy()
}

///|
pub impl CostFunction for CostFunctionView with fn gradient(self, grad, x) {
  self.inner.gradient(grad, x)
}

///|
pub impl CostFunction for CostFunctionView with fn value_and_gradient(
  self,
  grad,
  x,
) {
  self.inner.value_and_gradient(grad, x)
}

///|
pub impl CostFunction for CostFunctionView with fn jacobian(self, jacobian, x) {
  self.inner.jacobian(jacobian, x)
}

///|
pub extend CostFunctionView with CostFunction::{values, values_and_jacobian}

///|
pub fn Problem::set_current_value(
  self : Problem,
  current_value : @linear_algebra.QlArray,
) -> Unit {
  self.current_value = current_value.copy()
}

///|
/// Returns a snapshot of the current value (K0033).
pub fn Problem::current_value(self : Problem) -> @linear_algebra.QlArray {
  self.current_value.copy()
}

///|
pub fn Problem::set_function_value(
  self : Problem,
  function_value : Double,
) -> Unit {
  self.function_value = function_value
}

///|
pub fn Problem::function_value(self : Problem) -> Double {
  self.function_value
}

///|
pub fn Problem::set_gradient_norm_value(
  self : Problem,
  squared_norm : Double,
) -> Unit {
  self.squared_norm = squared_norm
}

///|
pub fn Problem::gradient_norm_value(self : Problem) -> Double {
  self.squared_norm
}

///|
pub fn Problem::function_evaluation(self : Problem) -> Int32 {
  self.function_evaluation
}

///|
pub fn Problem::gradient_evaluation(self : Problem) -> Int32 {
  self.gradient_evaluation
}
