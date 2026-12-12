"""QuantLib-Python reference for examples/equity_option.

Mirrors QuantLib Examples/EquityOption/EquityOption.cpp (same inputs, engines
and seeds) and prints the NPV of every row with 17 significant digits.

    python3 reference.py            # needs the QuantLib wheel (1.44 used here)
"""
import QuantLib as ql

today = ql.Date(15, ql.May, 1998)
settlement = ql.Date(17, ql.May, 1998)
ql.Settings.instance().evaluationDate = today

calendar = ql.TARGET()
option_type = ql.Option.Put
underlying, strike = 36.0, 40.0
dividend_yield, risk_free_rate, volatility = 0.00, 0.06, 0.20
maturity = ql.Date(17, ql.May, 1999)
day_counter = ql.Actual365Fixed()

exercise_dates = [settlement + ql.Period(3 * i, ql.Months) for i in range(1, 5)]
european_exercise = ql.EuropeanExercise(maturity)
bermudan_exercise = ql.BermudanExercise(exercise_dates)
american_exercise = ql.AmericanExercise(settlement, maturity)

underlying_h = ql.QuoteHandle(ql.SimpleQuote(underlying))
flat_ts = ql.YieldTermStructureHandle(ql.FlatForward(settlement, risk_free_rate, day_counter))
flat_div = ql.YieldTermStructureHandle(ql.FlatForward(settlement, dividend_yield, day_counter))
flat_vol = ql.BlackVolTermStructureHandle(ql.BlackConstantVol(settlement, calendar, volatility, day_counter))
payoff = ql.PlainVanillaPayoff(option_type, strike)
bsm = ql.BlackScholesMertonProcess(underlying_h, flat_div, flat_ts, flat_vol)

european = ql.VanillaOption(payoff, european_exercise)
bermudan = ql.VanillaOption(payoff, bermudan_exercise)
american = ql.VanillaOption(payoff, american_exercise)

rows = []  # (method, european, bermudan, american), None == N/A


def price(opt, engine):
    opt.setPricingEngine(engine)
    return opt.NPV()


rows.append(("Black-Scholes", price(european, ql.AnalyticEuropeanEngine(bsm)), None, None))

def black_vasicek_npv(vasicek, correlation):
    """AnalyticBlackVasicekEngine is not exposed by the QuantLib-Python (SWIG)
    wrapper, so replay analyticeuropeanvasicekengine.cpp::calculate() here,
    using QuantLib's own Vasicek, SimpsonIntegral and normal CDF."""
    import math
    T = day_counter.yearFraction(settlement, maturity)
    kappa, sigma_r = 0.3, 0.15  # a, sigma of the Vasicek model below
    sigma_s = volatility
    zcb = vasicek.discountBond(0.0, T, risk_free_rate)

    def integrand(u):
        g = (1.0 - math.exp(-kappa * (T - u))) / kappa
        return (sigma_s ** 2 + 2 * correlation * sigma_s * sigma_r * g
                + sigma_r ** 2 * g * g)

    upsilon = ql.SimpsonIntegral(1e-5, 1000)(integrand, 0.0, T)
    eps = -1.0  # put
    cdf = ql.CumulativeNormalDistribution()
    d_pos = (math.log((underlying / strike) / zcb) + upsilon / 2) / math.sqrt(upsilon)
    d_neg = (math.log((underlying / strike) / zcb) - upsilon / 2) / math.sqrt(upsilon)
    return eps * (underlying * cdf(eps * d_pos) - zcb * strike * cdf(eps * d_neg))


vasicek = ql.Vasicek(risk_free_rate, 0.3, 0.3, 0.15, 0.0)
rows.append(("Black Vasicek Model", black_vasicek_npv(vasicek, 0.5), None, None))

heston_process = ql.HestonProcess(flat_ts, flat_div, underlying_h,
                                  volatility ** 2, 1.0, volatility ** 2, 0.001, 0.0)
heston_model = ql.HestonModel(heston_process)
rows.append(("Heston semi-analytic", price(european, ql.AnalyticHestonEngine(heston_model)), None, None))

bates_process = ql.BatesProcess(flat_ts, flat_div, underlying_h,
                                volatility ** 2, 1.0, volatility ** 2, 0.001, 0.0,
                                1e-14, 1e-14, 1e-14)
bates_model = ql.BatesModel(bates_process)
rows.append(("Bates semi-analytic", price(european, ql.BatesEngine(bates_model)), None, None))

rows.append(("Barone-Adesi/Whaley", None, None,
             price(american, ql.BaroneAdesiWhaleyApproximationEngine(bsm))))
rows.append(("Bjerksund/Stensland", None, None,
             price(american, ql.BjerksundStenslandApproximationEngine(bsm))))
for label, scheme in (("fast", ql.QdFpAmericanEngine.fastScheme()),
                      ("accurate", ql.QdFpAmericanEngine.accurateScheme()),
                      ("high precision", ql.QdFpAmericanEngine.highPrecisionScheme())):
    rows.append(("QD+ fixed-point (%s)" % label, None, None,
                 price(american, ql.QdFpAmericanEngine(bsm, scheme))))

rows.append(("Integral", price(european, ql.IntegralEngine(bsm)), None, None))

time_steps = 801
fd = ql.FdBlackScholesVanillaEngine(bsm, time_steps, time_steps - 1)
rows.append(("Finite differences", price(european, fd), price(bermudan, fd), price(american, fd)))

for label, tree in (("Binomial Jarrow-Rudd", "jr"),
                    ("Binomial Cox-Ross-Rubinstein", "crr"),
                    ("Additive equiprobabilities", "eqp"),
                    ("Binomial Trigeorgis", "trigeorgis"),
                    ("Binomial Tian", "tian"),
                    ("Binomial Leisen-Reimer", "lr"),
                    ("Binomial Joshi", "joshi4")):
    eng = ql.BinomialVanillaEngine(bsm, tree, time_steps)
    rows.append((label, price(european, eng), price(bermudan, eng), price(american, eng)))

mc_seed = 42
rows.append(("MC (crude)", price(european, ql.MCEuropeanEngine(
    bsm, "PseudoRandom", timeSteps=1, requiredTolerance=0.02, seed=mc_seed)), None, None))
rows.append(("QMC (Sobol)", price(european, ql.MCEuropeanEngine(
    bsm, "LowDiscrepancy", timeSteps=1, requiredSamples=32768)), None, None))
rows.append(("MC (Longstaff Schwartz)", None, None, price(american, ql.MCAmericanEngine(
    bsm, "PseudoRandom", timeSteps=100, antitheticVariate=True, nCalibrationSamples=4096,
    requiredTolerance=0.02, seed=mc_seed))))

print("QuantLib-Python", ql.__version__)
print("method|european|bermudan|american")
for name, e, b, a in rows:
    print("|".join([name] + ["N/A" if v is None else repr(v) for v in (e, b, a)]))
