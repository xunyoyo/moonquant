// Ported from QuantLib v1.44 ql/pricingengines/bond/bondfunctions.hpp.
// Ported from QuantLib v1.44 ql/pricingengines/bond/bondfunctions.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2009 Nathan Abbott
// Copyright (C) 2007, 2008, 2009, 2010 Ferdinando Ametrano
// Copyright (C) 2007 Chiara Fornarola
// Copyright (C) 2008 Simon Ibbotson
// Copyright (C) 2004 M-Dimension Consulting Inc.
// Copyright (C) 2005, 2006, 2007, 2008, 2009 StatPro Italia srl
// Copyright (C) 2004 Jeff Yu

///|
/// Bond adapters for cash-flow calculations. Prices are per 100 of current
/// notional. The adapters pass false for inclusion of settlement-date flows.
pub struct BondFunctions {}

///|
fn bond_settlement(
  bond : &Bond,
  date : @time.Date,
) -> @time.Date raise @base.QlError {
  if @base.is_null(date) {
    bond.settlement_date()
  } else {
    date
  }
}

///|
fn tradable_bond_settlement(
  bond : &Bond,
  date : @time.Date,
  curve_price~ : Bool = false,
) -> @time.Date raise @base.QlError {
  let settlement = bond_settlement(bond, date)
  if !BondFunctions::isTradable(bond, settlement_date=settlement) {
    let maturity = bond.maturity_date()
    let detail = if curve_price { " settlement date" } else { "" }
    @base.ql_require(
      false,
      "non tradable at \{settlement}\{detail} (maturity being \{maturity})",
    )
  }
  settlement
}

///|
pub fn BondFunctions::startDate(bond : &Bond) -> @time.Date raise @base.QlError {
  @core.CashFlows::startDate(bond.bond_base().cashflows_)
}

///|
pub fn BondFunctions::maturityDate(
  bond : &Bond,
) -> @time.Date raise @base.QlError {
  @core.CashFlows::maturityDate(bond.bond_base().cashflows_)
}

///|
pub fn BondFunctions::isTradable(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Bool raise @base.QlError {
  bond.notional(date=bond_settlement(bond, settlement_date)) != 0.0
}

///|
/// Previous cash flow and reverse traversal over a snapshot of the base leg.
pub fn BondFunctions::previousCashFlow(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @core.CashFlowCursor? raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::previousCashFlow(
    bond.cashflows(),
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
/// Next cash flow and forward traversal over a snapshot of the base leg.
pub fn BondFunctions::nextCashFlow(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @core.CashFlowCursor? raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::nextCashFlow(
    bond.cashflows(),
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::previousCashFlowDate(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::previousCashFlowDate(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::nextCashFlowDate(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::nextCashFlowDate(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::previousCashFlowAmount(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::previousCashFlowAmount(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::nextCashFlowAmount(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::nextCashFlowAmount(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::previousCouponRate(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::previousCouponRate(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::nextCouponRate(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  @core.CashFlows::nextCouponRate(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accrualStartDate(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::accrualStartDate(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accrualEndDate(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::accrualEndDate(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::referencePeriodStart(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::referencePeriodStart(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::referencePeriodEnd(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> @time.Date raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::referencePeriodEnd(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accrualPeriod(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::accrualPeriod(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accrualDays(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Int32 raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::accrualDays(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accruedPeriod(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::accruedPeriod(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accruedDays(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Int32 raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::accruedDays(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::accruedAmount(
  bond : &Bond,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  if !BondFunctions::isTradable(bond, settlement_date=settlement) {
    return 0.0
  }
  let amount = @core.CashFlows::accruedAmount(
    bond.bond_base().cashflows_,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  amount * 100.0 / bond.notional(date=settlement)
}

///|
pub fn BondFunctions::cleanPrice(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  BondFunctions::dirtyPrice(bond, discount_curve, settlement_date=settlement) -
  bond.accrued_amount(date=settlement)
}

///|
pub fn BondFunctions::dirtyPrice(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(
    bond,
    settlement_date,
    curve_price=true,
  )
  let value = @core.CashFlows::npv(
    bond.bond_base().cashflows_,
    discount_curve,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  value * 100.0 / bond.notional(date=settlement)
}

///|
pub fn BondFunctions::bps(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  let value = @core.CashFlows::bps(
    bond.bond_base().cashflows_,
    discount_curve,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  value * 100.0 / bond.notional(date=settlement)
}

///|
pub fn BondFunctions::atmRate(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  settlement_date~ : @time.Date = @base.null(),
  price~ : BondPrice = Default::default(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  let target_npv = if price.is_valid() {
    let amount = price.amount()
    let accrued = if price.type_() == Clean {
      bond.accrued_amount(date=settlement)
    } else {
      0.0
    }
    let dirty_price = amount + accrued
    dirty_price / 100.0 * bond.notional(date=settlement)
  } else {
    @base.null()
  }
  @core.CashFlows::atmRate(
    bond.bond_base().cashflows_,
    discount_curve,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
    npv_date=settlement,
    target_npv~,
  )
}

///|
pub fn BondFunctions::cleanPrice_at_yield(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  BondFunctions::dirtyPrice_at_yield(bond, rate, settlement_date~) -
  bond.accrued_amount(date=settlement_date)
}

///|
pub fn BondFunctions::cleanPrice_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::cleanPrice_at_yield(bond, interest_rate, settlement_date~)
}

///|
pub fn BondFunctions::dirtyPrice_at_yield(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  let value = @core.CashFlows::npv_at_yield(
    bond.bond_base().cashflows_,
    rate,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  value * 100.0 / bond.notional(date=settlement)
}

///|
pub fn BondFunctions::dirtyPrice_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::dirtyPrice_at_yield(bond, interest_rate, settlement_date~)
}

///|
pub fn BondFunctions::bps_at_yield(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  let value = @core.CashFlows::bps_at_yield(
    bond.bond_base().cashflows_,
    rate,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  value * 100.0 / bond.notional(date=settlement)
}

///|
pub fn BondFunctions::bps_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::bps_at_yield(bond, interest_rate, settlement_date~)
}

///|
fn bond_dirty_quote(
  bond : &Bond,
  price : BondPrice,
  settlement : @time.Date,
) -> Double raise @base.QlError {
  let amount = price.amount()
  if price.type_() == Clean {
    amount + bond.accrued_amount(date=settlement)
  } else {
    amount
  }
}

///|
pub fn BondFunctions::yield_rate(
  bond : &Bond,
  price : BondPrice,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.05,
) -> Double raise @base.QlError {
  let solver = @solvers1d.NewtonSafe::new()
  solver.set_max_evaluations(max_iterations)
  BondFunctions::yield_with_solver(
    solver,
    bond,
    price,
    day_counter,
    compounding,
    frequency,
    settlement_date~,
    accuracy~,
    guess~,
  )
}

///|
pub fn BondFunctions::yield_with_solver(
  solver : &@core.CashFlowYieldSolver,
  bond : &Bond,
  price : BondPrice,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  guess~ : Double = 0.05,
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  let target_npv = bond_dirty_quote(bond, price, settlement) /
    (100.0 / bond.notional(date=settlement))
  @core.CashFlows::yield_with_solver(
    solver,
    bond.bond_base().cashflows_,
    target_npv,
    day_counter,
    compounding,
    frequency,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
    npv_date=settlement,
    accuracy~,
    guess~,
  )
}

///|
pub fn BondFunctions::duration(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  duration_type~ : @core.DurationType = Modified,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::duration(
    bond.bond_base().cashflows_,
    rate,
    duration_type,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::duration_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  duration_type~ : @core.DurationType = Modified,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::duration(bond, interest_rate, duration_type~, settlement_date~)
}

///|
pub fn BondFunctions::convexity(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::convexity(
    bond.bond_base().cashflows_,
    rate,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::convexity_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::convexity(bond, interest_rate, settlement_date~)
}

///|
pub fn BondFunctions::basisPointValue(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::basisPointValue(
    bond.bond_base().cashflows_,
    rate,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::basisPointValue_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::basisPointValue(bond, interest_rate, settlement_date~)
}

///|
pub fn BondFunctions::yieldValueBasisPoint(
  bond : &Bond,
  rate : @curvebase.InterestRate,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  @core.CashFlows::yieldValueBasisPoint(
    bond.bond_base().cashflows_,
    rate,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
}

///|
pub fn BondFunctions::yieldValueBasisPoint_with_rate(
  bond : &Bond,
  rate : Double,
  day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let interest_rate = @curvebase.InterestRate::from_rate(
    rate, day_counter, compounding, frequency,
  )
  BondFunctions::yieldValueBasisPoint(bond, interest_rate, settlement_date~)
}

///|
pub fn BondFunctions::cleanPrice_z_spread(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  z_spread : Double,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = bond_settlement(bond, settlement_date)
  BondFunctions::dirtyPrice_z_spread(
    bond,
    discount_curve,
    z_spread,
    compounding,
    frequency,
    settlement_date=settlement,
  ) -
  bond.accrued_amount(date=settlement)
}

///|
#deprecated("Use cleanPrice_z_spread without a day counter")
pub fn BondFunctions::cleanPrice_z_spread_with_day_counter(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  z_spread : Double,
  _day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  BondFunctions::cleanPrice_z_spread(
    bond,
    discount_curve,
    z_spread,
    compounding,
    frequency,
    settlement_date~,
  )
}

///|
pub fn BondFunctions::dirtyPrice_z_spread(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  z_spread : Double,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  let value = @core.CashFlows::npv_z_spread(
    bond.bond_base().cashflows_,
    discount_curve,
    z_spread,
    compounding,
    frequency,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
  )
  value * 100.0 / bond.notional(date=settlement)
}

///|
#deprecated("Use dirtyPrice_z_spread without a day counter")
pub fn BondFunctions::dirtyPrice_z_spread_with_day_counter(
  bond : &Bond,
  discount_curve : &@yield.YieldTermStructure,
  z_spread : Double,
  _day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
) -> Double raise @base.QlError {
  BondFunctions::dirtyPrice_z_spread(
    bond,
    discount_curve,
    z_spread,
    compounding,
    frequency,
    settlement_date~,
  )
}

///|
pub fn BondFunctions::zSpread(
  bond : &Bond,
  price : BondPrice,
  discount_curve : &@yield.YieldTermStructure,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.0,
) -> Double raise @base.QlError {
  let settlement = tradable_bond_settlement(bond, settlement_date)
  // C++ adds zero for a dirty quote in this overload.
  let amount = price.amount()
  let accrued = if price.type_() == Clean {
    bond.accrued_amount(date=settlement)
  } else {
    0.0
  }
  let target_npv = (amount + accrued) / (100.0 / bond.notional(date=settlement))
  @core.CashFlows::zSpread(
    bond.bond_base().cashflows_,
    target_npv,
    discount_curve,
    compounding,
    frequency,
    include_settlement_date_flows=Some(false),
    settlement_date=settlement,
    npv_date=settlement,
    accuracy~,
    max_iterations~,
    guess~,
  )
}

///|
#deprecated("Use zSpread without a day counter")
pub fn BondFunctions::zSpread_with_day_counter(
  bond : &Bond,
  price : BondPrice,
  discount_curve : &@yield.YieldTermStructure,
  _day_counter : @time.DayCounter,
  compounding : @curvebase.Compounding,
  frequency : @time.Frequency,
  settlement_date~ : @time.Date = @base.null(),
  accuracy~ : Double = 1.0e-10,
  max_iterations~ : Int32 = 100,
  guess~ : Double = 0.0,
) -> Double raise @base.QlError {
  BondFunctions::zSpread(
    bond,
    price,
    discount_curve,
    compounding,
    frequency,
    settlement_date~,
    accuracy~,
    max_iterations~,
    guess~,
  )
}
