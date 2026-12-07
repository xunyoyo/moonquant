// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmsimplestoragecondition.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/stepconditions/fdmsimplestoragecondition.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2011 Klaus Spanderen
// Copyright (C) 2014 Ralph Schreyer

///|
/// Applies the bang-bang storage strategy on configured exercise times.
pub struct FdmSimpleStorageCondition {
  priv exercise_times : Array[Double]
  priv mesher : &@grid.FdmMesher
  priv calculator : &FdmInnerValueCalculator
  priv change_rate : Double
  priv x : Array[Double]
  priv y : Array[Double]
}

///|
pub fn FdmSimpleStorageCondition::new(
  exercise_times : Array[Double],
  mesher : &@grid.FdmMesher,
  calculator : &FdmInnerValueCalculator,
  change_rate : Double,
) -> FdmSimpleStorageCondition {
  let layout = mesher.layout()
  let x = []
  let y = []
  let iter = layout.begin()
  for _ in 0..<layout.size() {
    let coordinates = iter.coordinates()
    if coordinates[1] == 0 {
      x.push(mesher.location(iter, 0))
    }
    if coordinates[0] == 0 {
      y.push(mesher.location(iter, 1))
    }
    iter.next()
  }
  {
    exercise_times: exercise_times.copy(),
    mesher,
    calculator,
    change_rate,
    x,
    y,
  }
}

///|
pub fn FdmSimpleStorageCondition::applyTo(
  self : FdmSimpleStorageCondition,
  values : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise {
  if !self.exercise_times.contains(time) {
    return
  }
  @base.ql_require(
    self.mesher.layout().size() == values.length(),
    "inconsistent array dimensions",
  )
  let matrix = @linear_algebra.Matrix::from_iter(
    self.y.length(),
    self.x.length(),
    values.iter(),
  )
  let interpolation = @interpolations.BilinearInterpolation::new(
    self.x,
    self.y,
    matrix,
  )
  let result = values.copy()
  let layout = self.mesher.layout()
  let iter = layout.begin()
  for _ in 0..<layout.size() {
    let coordinates = iter.coordinates()
    let x = self.x[coordinates[0]]
    let y = self.y[coordinates[1]]
    let price = FdmInnerValueCalculator::innerValue(self.calculator, iter, time)
    let withdraw_room = y - self.y[0]
    let max_withdraw = if withdraw_room < self.change_rate {
      withdraw_room
    } else {
      self.change_rate
    }
    let sell_price = interpolation.call(x, y - max_withdraw)
    let inject_room = self.y[self.y.length() - 1] - y
    let max_inject = if inject_room < self.change_rate {
      inject_room
    } else {
      self.change_rate
    }
    let buy_price = interpolation.call(x, y + max_inject)
    let buy_value = buy_price - price * max_inject
    let sell_value = sell_price + price * max_withdraw
    let current_value = if buy_value > sell_value {
      buy_value
    } else {
      sell_value
    }
    let mut current = if values[iter.index()] > current_value {
      values[iter.index()]
    } else {
      current_value
    }
    let lower = y - max_withdraw
    let upper = y + max_inject
    for index in 0..<self.y.length() {
      let candidate_y = self.y[index]
      if candidate_y > lower && candidate_y < upper && candidate_y != y {
        let change = candidate_y - y
        let storage_price = interpolation.call(x, candidate_y)
        let candidate_value = storage_price - change * price
        if candidate_value > current {
          current = candidate_value
        }
      }
    }
    result[iter.index()] = current
    iter.next()
  }
  for index in 0..<values.length() {
    values[index] = result[index]
  }
}

///|
pub fn FdmSimpleStorageCondition::as_step_condition(
  self : FdmSimpleStorageCondition,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) raise { self.applyTo(state, time) })
}
