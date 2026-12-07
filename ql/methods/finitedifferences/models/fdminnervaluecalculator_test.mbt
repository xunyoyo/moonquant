// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdminnervaluecalculator.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen

///|
priv struct TestGrid {
  axes : Array[Array[Double]]
  base : @grid.FdmMesherBase
}

///|
fn TestGrid::new(axes : Array[Array[Double]]) -> TestGrid {
  {
    axes,
    base: @grid.FdmMesherBase::new(
      @grid.FdmLinearOpLayout::new(axes.map(axis => axis.length())),
    ),
  }
}

///|
impl @grid.FdmMesher for TestGrid with fn base(self) {
  self.base
}

///|
impl @grid.FdmMesher for TestGrid with fn location(self, iter, dir) {
  self.axes[dir][iter.coordinates()[dir]]
}

///|
impl @grid.FdmMesher for TestGrid with fn dminus(self, iter, dir) {
  let index = iter.coordinates()[dir]
  self.axes[dir][index] - self.axes[dir][index - 1]
}

///|
impl @grid.FdmMesher for TestGrid with fn dplus(self, iter, dir) {
  let index = iter.coordinates()[dir]
  self.axes[dir][index + 1] - self.axes[dir][index]
}

///|
impl @grid.FdmMesher for TestGrid with fn locations(self, dir) {
  let layout = self.base.layout()
  let iter = layout.begin()
  let values = []
  for _ in 0..<layout.size() {
    values.push(self.axes[dir][iter.coordinates()[dir]])
    iter.next()
  }
  @linear_algebra.QlArray::from_iter(values.iter())
}

///|
priv struct TestPayoff {
  value : (Double) -> Double raise
}

///|
impl @valuation.Payoff for TestPayoff with fn name(_) {
  "Test payoff"
}

///|
impl @valuation.Payoff for TestPayoff with fn description(_) {
  "Test payoff"
}

///|
impl @valuation.Payoff for TestPayoff with fn evaluate(self, price) {
  (self.value)(price)
}

///|
priv struct DerivedCalculator {
  point : (@grid.FdmLinearOpIterator, Double) -> Double raise
  average : (
    &@models.FdmInnerValueCalculator,
    @grid.FdmLinearOpIterator,
    Double,
  ) -> Double raise
}

///|
impl @models.FdmInnerValueCalculator for DerivedCalculator with fn innerValue(
  self,
  iter,
  t,
) {
  (self.point)(iter, t)
}

///|
impl @models.FdmInnerValueCalculator for DerivedCalculator with fn avgInnerValue(
  self,
  iter,
  t,
) {
  (self.average)(self, iter, t)
}

///|
fn check_partial_cache(
  query : (@grid.FdmLinearOpIterator, Double) -> Double raise,
) -> Unit raise {
  let iter = @grid.FdmLinearOpIterator::with_dimensions([2])
  let first = Ok(query(iter, 0.0)) catch { error => Err(error) }
  assert_true(first is Err(@base.QlError::Failure("second node")))
  assert_eq(query(iter, 1.0), 1.0)
  iter.next()
  assert_eq(query(iter, 1.0), 0.0)
}

///|
test "failed first fill retains written and zero-initialized nodes" {
  let payoff = TestPayoff::{
    value: fn(price) raise {
      if price > 1.5 {
        @base.ql_fail("second node")
      }
      price
    },
  }
  let linear_grid = TestGrid::new([[1.0, 2.0]])
  let log_grid = TestGrid::new([[0.0, @math.ln(2.0)]])
  for via_trait in [false, true] {
    let linear = @models.FdmCellAveragingInnerValue::new(payoff, linear_grid, 0)
    let log = @models.FdmLogInnerValue::new(payoff, log_grid, 0)
    if via_trait {
      for calc in ([linear, log] : Array[&@models.FdmInnerValueCalculator]) {
        check_partial_cache(fn(iter, t) raise { calc.avgInnerValue(iter, t) })
      }
    } else {
      check_partial_cache(fn(iter, t) raise { linear.avgInnerValue(iter, t) })
      check_partial_cache(fn(iter, t) raise { log.avgInnerValue(iter, t) })
    }
  }
  // Delegate averaging from an external calculator, including through the log wrapper.
  let linear = @models.FdmCellAveragingInnerValue::new(payoff, linear_grid, 0)
  let log = @models.FdmLogInnerValue::new(payoff, log_grid, 0)
  let derived_linear = DerivedCalculator::{
    point: fn(iter, t) raise { linear.innerValue(iter, t) },
    average: fn(receiver, iter, t) raise {
      linear.avgInnerValue(iter, t, receiver~)
    },
  }
  let derived_log = DerivedCalculator::{
    point: fn(iter, t) raise { log.innerValue(iter, t) },
    average: fn(receiver, iter, t) raise {
      log.avgInnerValue(iter, t, receiver~)
    },
  }
  for
    calc in (
      [derived_linear, derived_log] : Array[&@models.FdmInnerValueCalculator]) {
    check_partial_cache(fn(iter, t) raise { calc.avgInnerValue(iter, t) })
  }
}

///|
test "inherited averages use the virtual point value at boundaries and on integration error" {
  let grid = TestGrid::new([[0.0, 1.0, 2.0]])
  let payoff = TestPayoff::{ value: fn(_) { -1.0 }, }
  let linear = @models.FdmCellAveragingInnerValue::new(payoff, grid, 0)
  let log = @models.FdmLogInnerValue::new(payoff, grid, 0)
  let linear_derived = DerivedCalculator::{
    point: fn(_, t) { t },
    average: fn(receiver, iter, t) raise {
      linear.avgInnerValue(iter, t, receiver~)
    },
  }
  let log_derived = DerivedCalculator::{
    point: fn(_, t) { t },
    average: fn(receiver, iter, t) raise {
      log.avgInnerValue(iter, t, receiver~)
    },
  }
  for
    calc in (
      [linear_derived, log_derived] : Array[&@models.FdmInnerValueCalculator]) {
    let iter = grid.base.layout().begin()
    assert_eq(calc.avgInnerValue(iter, 2.0), 2.0)
    iter.next()
    assert_eq(calc.avgInnerValue(iter, 3.0), 2.0)
    assert_eq(calc.innerValue(iter, 3.0), 3.0)
    iter.next()
    assert_eq(calc.avgInnerValue(iter, 4.0), 2.0)
  }
}

///|
test "cell average integrates the mapped payoff across a nonuniform cell" {
  let grid = TestGrid::new([[9.0, 10.0], [1.0, 2.0, 4.0]])
  let payoff = TestPayoff::{ value: fn(x) { x * x }, }
  let calc = @models.FdmCellAveragingInnerValue::new(payoff, grid, 1, grid_mapping=fn(
    x,
  ) {
    2.0 * x
  })
  let iter = @grid.FdmLinearOpIterator::with_state([2, 3], [1, 1], 3)
  assert_eq(calc.innerValue(iter, 0.0), 16.0)
  // The average of 4*x^2 over [1.5, 3] is exactly 21.
  assert_eq(calc.avgInnerValue(iter, 0.0), 21.0)
}

///|
test "log basket evaluates all dimensions and zero calculator returns zero" {
  let grid = TestGrid::new([[0.0], [0.0, @math.ln(2.0)]])
  let payoff = TestPayoff::{ value: fn(x) { x }, }
  let basket = @models.FdmLogBasketInnerValue::new(
    @options.SpreadBasketPayoff::new(payoff),
    grid,
  )
  let iter = @grid.FdmLinearOpIterator::with_state([1, 2], [0, 1], 1)
  assert_true((basket.innerValue(iter, 0.0) + 1.0).abs() < 1.0e-14)
  assert_eq(basket.avgInnerValue(iter, 0.0), basket.innerValue(iter, 0.0))
  let derived : &@models.FdmInnerValueCalculator = DerivedCalculator::{
    point: fn(_, t) { t },
    average: fn(receiver, iter, t) raise {
      basket.avgInnerValue(iter, t, receiver~)
    },
  }
  assert_eq(derived.avgInnerValue(iter, 3.0), 3.0)
  let zero : &@models.FdmInnerValueCalculator = @models.FdmZeroInnerValue::new()
  assert_eq(zero.innerValue(iter, 1.0), 0.0)
  assert_eq(zero.avgInnerValue(iter, 1.0), 0.0)
}
