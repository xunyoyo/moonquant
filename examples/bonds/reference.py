# Reference values for examples/bonds: QuantLib-Python port of
# reference/QuantLib/Examples/Bonds/Bonds.cpp (same inputs, same order).
#
# Usage:  python3 reference.py      (needs `pip install QuantLib==1.44`)
#
# Prints every number with 17 significant digits, one "key value" per line,
# so REFERENCE.md and the MoonBit regression test can be filled from it.
import QuantLib as ql

print("# QuantLib-Python", ql.__version__)

calendar = ql.TARGET()
settlementDate = ql.Date(18, ql.September, 2008)
settlementDays = 3
todaysDate = calendar.advance(settlementDate, -settlementDays, ql.Days)
ql.Settings.instance().evaluationDate = todaysDate

print("today", todaysDate.serialNumber(), todaysDate)
print("settlement", settlementDate.serialNumber(), settlementDate)

# ---- bond discounting curve ----
redemption = 100.0
issueDates = [ql.Date(15, ql.March, 2005), ql.Date(15, ql.June, 2005),
              ql.Date(30, ql.June, 2006), ql.Date(15, ql.November, 2002),
              ql.Date(15, ql.May, 1987)]
maturities = [ql.Date(31, ql.August, 2010), ql.Date(31, ql.August, 2011),
              ql.Date(31, ql.August, 2013), ql.Date(15, ql.August, 2018),
              ql.Date(15, ql.May, 2038)]
couponRates = [0.02375, 0.04625, 0.03125, 0.04000, 0.04500]
marketQuotes = [100.390625, 106.21875, 100.59375, 101.6875, 102.140625]

quoteHandles = []
for q in marketQuotes:
    quoteHandles.append(ql.QuoteHandle(ql.SimpleQuote(q)))

bondHelpers = []
for i in range(5):
    schedule = ql.Schedule(issueDates[i], maturities[i], ql.Period(ql.Semiannual),
                           calendar, ql.Unadjusted, ql.Unadjusted,
                           ql.DateGeneration.Backward, False)
    bondHelpers.append(ql.FixedRateBondHelper(
        quoteHandles[i], settlementDays, 100.0, schedule, [couponRates[i]],
        ql.ActualActual(ql.ActualActual.Bond), ql.Unadjusted, redemption,
        issueDates[i]))

termStructureDayCounter = ql.Actual365Fixed()
bondCurve = ql.PiecewiseLogLinearDiscount(todaysDate, bondHelpers, termStructureDayCounter)

# ---- euribor forecasting curve ----
depositDayCounter = ql.Actual360()
fixingDays = 2
d6m = ql.DepositRateHelper(ql.QuoteHandle(ql.SimpleQuote(0.03385)),
                           ql.Period(6, ql.Months), fixingDays, calendar,
                           ql.ModifiedFollowing, True, depositDayCounter)
euribor6mForSwaps = ql.Euribor6M()
swaps = []
for years, rate in [(2, 0.0295), (3, 0.0323), (5, 0.0359), (10, 0.0412), (15, 0.0433)]:
    swaps.append(ql.SwapRateHelper(ql.QuoteHandle(ql.SimpleQuote(rate)),
                                   ql.Period(years, ql.Years), calendar,
                                   ql.Annual, ql.Unadjusted,
                                   ql.Thirty360(ql.Thirty360.European),
                                   euribor6mForSwaps))
spotDate = calendar.advance(todaysDate, fixingDays, ql.Days)
depoSwapCurve = ql.PiecewiseLogLinearDiscount(spotDate, [d6m] + swaps, termStructureDayCounter)

# bootstrapped curve nodes
for name, curve in (("bondcurve", bondCurve), ("deposwapcurve", depoSwapCurve)):
    for d, df in curve.nodes():
        print("%s.node %d %.17g" % (name, d.serialNumber(), df))

# ---- pricing ----
discounting = ql.RelinkableYieldTermStructureHandle()
forecasting = ql.RelinkableYieldTermStructureHandle()
faceAmount = 100
bondEngine = ql.DiscountingBondEngine(discounting)

zeroCouponBond = ql.ZeroCouponBond(settlementDays, ql.TARGET(), faceAmount,
                                   ql.Date(15, ql.August, 2013), ql.Following,
                                   116.92, ql.Date(15, ql.August, 2003))
zeroCouponBond.setPricingEngine(bondEngine)

fixedBondSchedule = ql.Schedule(ql.Date(15, ql.May, 2007), ql.Date(15, ql.May, 2017),
                                ql.Period(ql.Annual), ql.TARGET(), ql.Unadjusted,
                                ql.Unadjusted, ql.DateGeneration.Backward, False)
fixedRateBond = ql.FixedRateBond(settlementDays, faceAmount, fixedBondSchedule,
                                 [0.045], ql.ActualActual(ql.ActualActual.Bond),
                                 ql.ModifiedFollowing, 100.0, ql.Date(15, ql.May, 2007))
fixedRateBond.setPricingEngine(bondEngine)

euribor6m = ql.Euribor(ql.Period(6, ql.Months), forecasting)
euribor6m.addFixing(ql.Date(18, ql.October, 2007), 0.026)
euribor6m.addFixing(ql.Date(17, ql.April, 2008), 0.028)

floatingBondSchedule = ql.Schedule(ql.Date(21, ql.October, 2005), ql.Date(21, ql.October, 2010),
                                   ql.Period(ql.Semiannual), ql.TARGET(), ql.Unadjusted,
                                   ql.Unadjusted, ql.DateGeneration.Backward, True)
floatingRateBond = ql.FloatingRateBond(settlementDays, faceAmount, floatingBondSchedule,
                                       euribor6m, ql.Actual360(), ql.ModifiedFollowing, 2,
                                       [1.0], [0.001], [], [], False, 100.0,
                                       ql.Date(21, ql.October, 2005))
floatingRateBond.setPricingEngine(bondEngine)

pricer = ql.BlackIborCouponPricer()
vol = ql.OptionletVolatilityStructureHandle(
    ql.ConstantOptionletVolatility(settlementDays, calendar, ql.ModifiedFollowing,
                                   0.0, ql.Actual365Fixed()))
pricer.setCapletVolatility(vol)
ql.setCouponPricer(floatingRateBond.cashflows(), pricer)

forecasting.linkTo(depoSwapCurve)
discounting.linkTo(bondCurve)

for name, b in (("zc", zeroCouponBond), ("fixed", fixedRateBond), ("floating", floatingRateBond)):
    print("%s.npv %.17g" % (name, b.NPV()))
    print("%s.clean %.17g" % (name, b.cleanPrice()))
    print("%s.dirty %.17g" % (name, b.dirtyPrice()))
    print("%s.accrued %.17g" % (name, b.accruedAmount()))
    if name != "zc":
        print("%s.prevcoupon %.17g" % (name, b.previousCouponRate()))
        print("%s.nextcoupon %.17g" % (name, b.nextCouponRate()))
    print("%s.yield %.17g" % (name, b.bondYield(ql.Actual360(), ql.Compounded, ql.Annual)))

y = floatingRateBond.bondYield(ql.Actual360(), ql.Compounded, ql.Annual)
print("floating.yield_to_clean %.17g" % floatingRateBond.cleanPrice(
    y, ql.Actual360(), ql.Compounded, ql.Annual, settlementDate))
print("floating.clean_to_yield %.17g" % floatingRateBond.bondYield(
    ql.BondPrice(floatingRateBond.cleanPrice(), ql.BondPrice.Clean),
    ql.Actual360(), ql.Compounded, ql.Annual, settlementDate))
