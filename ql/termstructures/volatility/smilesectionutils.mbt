// Ported from QuantLib v1.44 ql/termstructures/volatility/smilesectionutils.hpp.
// Ported from QuantLib v1.44 ql/termstructures/volatility/smilesectionutils.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2013, 2018 Peter Caspers

///|
pub struct SmileSectionUtils {
  money_grid_ : Array[Double]
  call_prices_ : Array[Double]
  strike_grid_ : Array[Double]
  left_index_ : Int32
  right_index_ : Int32
  atm_level_ : Double
}

///|
pub fn SmileSectionUtils::new(
  section : &SmileSection,
  moneyness_grid? : Array[Double],
  atm? : Double,
  delete_arbitrage_points? : Bool,
) -> SmileSectionUtils raise @base.QlError {
  let supplied_grid = moneyness_grid.unwrap_or([])
  if !supplied_grid.is_empty() {
    if section.volatility_type() != Normal {
      @base.ql_require(
        supplied_grid[0] >= 0.0,
        "moneyness grid should only contain non negative values",
      )
    }
    for i in 0..<(supplied_grid.length() - 1) {
      @base.ql_require(
        supplied_grid[i] < supplied_grid[i + 1],
        "moneyness grid should contain strictly increasing values",
      )
    }
  }
  let atm_level = match atm {
    Some(level) if !@base.is_null(level) => level
    _ => section.atm_level()
  }
  @base.ql_require(
    atm_level != @base.QL_MAX_REAL,
    "atm level must be provided by source section or given in the constructor",
  )
  let grid = if supplied_grid.is_empty() {
    match section.volatility_type() {
      Normal =>
        [
          -0.20, -0.15, -0.10, -0.075, -0.05, -0.04, -0.03, -0.02, -0.015, -0.01,
          -0.0075, -0.005, -0.0025, 0.0, 0.0025, 0.005, 0.0075, 0.01, 0.015, 0.02,
          0.03, 0.04, 0.05, 0.075, 0.10, 0.15, 0.20,
        ]
      ShiftedLognormal =>
        [
          0.0, 0.01, 0.05, 0.10, 0.25, 0.40, 0.50, 0.60, 0.70, 0.80, 0.90, 1.0, 1.25,
          1.5, 1.75, 2.0, 5.0, 7.5, 10.0, 15.0, 20.0,
        ]
    }
  } else {
    supplied_grid
  }
  let shift = section.shift()
  let moneyness = []
  let strikes = []
  if section.volatility_type() == ShiftedLognormal && grid[0] > @base.QL_EPSILON {
    moneyness.push(0.0)
    strikes.push(-shift)
  }
  let mut min_added = false
  let mut max_added = false
  for value in grid {
    let strike = if section.volatility_type() == Normal {
      atm_level + value
    } else {
      value * (atm_level + shift) - shift
    }
    if (
        section.volatility_type() == ShiftedLognormal &&
        value <= @base.QL_EPSILON
      ) ||
      (strike >= section.min_strike() && strike <= section.max_strike()) {
      if !min_added || !@ql_math.close(strike, section.min_strike()) {
        moneyness.push(value)
        strikes.push(strike)
      }
      if @ql_math.close(strike, section.max_strike()) {
        max_added = true
      }
    } else {
      if strike < section.min_strike() && !min_added {
        moneyness.push(
          if section.volatility_type() == Normal {
            section.min_strike() - atm_level
          } else {
            (section.min_strike() + shift) / atm_level
          },
        )
        strikes.push(section.min_strike())
        min_added = true
      }
      if strike > section.max_strike() && !max_added {
        moneyness.push(
          if section.volatility_type() == Normal {
            section.max_strike() - atm_level
          } else {
            (section.max_strike() + shift) / atm_level
          },
        )
        strikes.push(section.max_strike())
        max_added = true
      }
    }
  }
  let calls = []
  if section.volatility_type() == ShiftedLognormal {
    calls.push(atm_level + shift)
  }
  let start = if section.volatility_type() == Normal { 0 } else { 1 }
  for i in start..<strikes.length() {
    calls.push(section.option_price(strikes[i], option_type=Call, discount=1.0))
  }
  let central_target = if section.volatility_type() == Normal {
    0.0
  } else {
    1.0
  }
  let mut central = 0
  for i in 0..<moneyness.length() {
    if moneyness[i] <= central_target - @base.QL_EPSILON {
      central = i + 1
    }
  }
  @base.ql_require(
    central < strikes.length() - 1 && central > 1,
    "Atm point in moneyness grid too close to boundary",
  )
  while central < strikes.length() - 1 &&
        !is_arbitrage_free(calls, strikes, central, central, central + 1) {
    central += 1
  }
  @base.ql_require(
    central < strikes.length(),
    "central index is at right boundary",
  )
  let mut left = central
  let mut right = central
  let mut done = false
  while !done {
    let mut is_free = true
    done = true
    while is_free && right < strikes.length() - 1 {
      right += 1
      is_free = is_arbitrage_free(calls, strikes, left, right, right) &&
        is_arbitrage_free(calls, strikes, left, right - 1, right)
    }
    if !is_free {
      right -= 1
    }
    is_free = true
    while is_free && left > 1 {
      left -= 1
      is_free = is_arbitrage_free(calls, strikes, left, left, right) &&
        is_arbitrage_free(calls, strikes, left, left + 1, right)
    }
    if !is_free {
      left += 1
    }
    if right < left {
      right = left
    }
    if delete_arbitrage_points.unwrap_or(false) && left > 1 {
      ignore(moneyness.remove(left - 1))
      ignore(strikes.remove(left - 1))
      ignore(calls.remove(left - 1))
      left -= 1
      if right > 0 {
        right -= 1
      }
      done = false
    }
    if delete_arbitrage_points.unwrap_or(false) && right < strikes.length() - 1 {
      ignore(moneyness.remove(right + 1))
      ignore(strikes.remove(right + 1))
      ignore(calls.remove(right + 1))
      if right > 0 {
        right -= 1
      }
      done = false
    }
  }
  @base.ql_require(
    right > left,
    "arbitrage free region must at least contain two points",
  )
  {
    money_grid_: moneyness,
    call_prices_: calls,
    strike_grid_: strikes,
    left_index_: left,
    right_index_: right,
    atm_level_: atm_level,
  }
}

///|
fn is_arbitrage_free(
  calls : Array[Double],
  strikes : Array[Double],
  i0 : Int32,
  i : Int32,
  i1 : Int32,
) -> Bool {
  if i == 0 {
    return true
  }
  let im = if i - 1 >= i0 { i - 1 } else { 0 }
  let q1 = (calls[i] - calls[im]) / (strikes[i] - strikes[im])
  if q1 < -1.0 || q1 > 0.0 {
    return false
  }
  if i >= i1 {
    return true
  }
  let q2 = (calls[i + 1] - calls[i]) / (strikes[i + 1] - strikes[i])
  q1 <= q2 && q2 <= 0.0
}

///|
pub fn SmileSectionUtils::arbitragefree_region(
  self : SmileSectionUtils,
) -> (Double, Double) {
  (self.strike_grid_[self.left_index_], self.strike_grid_[self.right_index_])
}

///|
pub fn SmileSectionUtils::arbitragefree_indices(
  self : SmileSectionUtils,
) -> (Int32, Int32) {
  (self.left_index_, self.right_index_)
}

///|
pub fn SmileSectionUtils::money_grid(self : SmileSectionUtils) -> Array[Double] {
  self.money_grid_.copy()
}

///|
pub fn SmileSectionUtils::strike_grid(
  self : SmileSectionUtils,
) -> Array[Double] {
  self.strike_grid_.copy()
}

///|
pub fn SmileSectionUtils::call_prices(
  self : SmileSectionUtils,
) -> Array[Double] {
  self.call_prices_.copy()
}

///|
pub fn SmileSectionUtils::atm_level(self : SmileSectionUtils) -> Double {
  self.atm_level_
}
