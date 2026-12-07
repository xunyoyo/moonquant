// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmdividendhandler.hpp.
// Ported from QuantLib v1.44 ql/methods/finitedifferences/utilities/fdmdividendhandler.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2008 Andreas Gaida
// Copyright (C) 2008 Ralph Schreyer
// Copyright (C) 2008, 2009 Ralph Schreyer
// Copyright (C) 2008, 2009 Klaus Spanderen
// Copyright (C) 2008 Klaus Spanderen

///|
/// Applies a cash dividend to the finite-difference equity grid.
pub struct FdmDividendHandler {
  priv equity : Array[Double]
  priv dates : Array[@time.Date]
  priv times : Array[Double]
  priv amounts : Array[Double]
  priv mesher : &@grid.FdmMesher
  priv equity_direction : Int32
}

///|
pub fn FdmDividendHandler::new(
  schedule : ArrayView[&@core.Dividend],
  mesher : &@grid.FdmMesher,
  reference_date : @time.Date,
  day_counter : @time.DayCounter,
  equity_direction : Int32,
) -> FdmDividendHandler raise @base.QlError {
  let layout = mesher.layout()
  let dimensions = layout.dim()
  @base.ql_require(
    equity_direction >= 0 && equity_direction < dimensions.length(),
    "equity direction out of range",
  )
  let amounts = Array::new(capacity=schedule.length())
  let dates = Array::new(capacity=schedule.length())
  let times = Array::new(capacity=schedule.length())
  for dividend in schedule {
    amounts.push(@core.CashFlow::amount(dividend))
    let date = dividend.date()
    dates.push(date)
    times.push(day_counter.year_fraction(reference_date, date))
  }
  let locations = mesher.locations(equity_direction)
  let spacing = layout.spacing()[equity_direction]
  let equity = Array::makei(dimensions[equity_direction], i => {
    @math.exp(locations[i * spacing])
  })
  { equity, dates, times, amounts, mesher, equity_direction, }
}

///|
/// Returns a copy of the dividend dates in schedule order (K0033).
pub fn FdmDividendHandler::dividend_dates(
  self : FdmDividendHandler,
) -> Array[@time.Date] {
  self.dates.copy()
}

///|
/// Returns a copy of the dividend times in schedule order (K0033).
pub fn FdmDividendHandler::dividend_times(
  self : FdmDividendHandler,
) -> Array[Double] {
  self.times.copy()
}

///|
/// Returns a copy of the dividend amounts in schedule order (K0033).
pub fn FdmDividendHandler::dividends(
  self : FdmDividendHandler,
) -> Array[Double] {
  self.amounts.copy()
}

///|
pub fn FdmDividendHandler::apply_to(
  self : FdmDividendHandler,
  state : @linear_algebra.QlArray,
  time : Double,
) -> Unit raise @base.QlError {
  guard self.times.search(time) is Some(event) else { return }
  let before = state.copy()
  let amount = self.amounts[event]
  let layout = self.mesher.layout()
  let dimensions = layout.dim()
  if dimensions.length() == 1 {
    self.apply_to_slice(state, before, amount, 0, 1)
  } else {
    let spacing = layout.spacing()
    let equity_spacing = spacing[self.equity_direction]
    // QuantLib visits the slices along each non-equity axis in layout order.
    for direction, size in dimensions {
      if direction != self.equity_direction {
        for j in 0..<size {
          self.apply_to_slice(
            state,
            before,
            amount,
            j * spacing[direction],
            equity_spacing,
          )
        }
      }
    }
  }
}

///|
fn FdmDividendHandler::apply_to_slice(
  self : FdmDividendHandler,
  state : @linear_algebra.QlArray,
  before : @linear_algebra.QlArray,
  amount : Double,
  offset : Int32,
  stride : Int32,
) -> Unit raise @base.QlError {
  let samples = Array::makei(self.equity.length(), i => {
    before[offset + i * stride]
  })
  let interpolation = @interpolations.LinearInterpolation::new(
    self.equity,
    samples,
  )
  let lowest_equity = self.equity[0]
  for i, equity in self.equity {
    let shifted = equity - amount
    let point = if lowest_equity < shifted { shifted } else { lowest_equity }
    state[offset + i * stride] = interpolation.call(
      point,
      allow_extrapolation=true,
    )
  }
}

///|
pub fn FdmDividendHandler::as_step_condition(
  self : FdmDividendHandler,
) -> @legacy.StepCondition[@linear_algebra.QlArray] {
  @legacy.StepCondition::new(fn(state, time) { self.apply_to(state, time) })
}
