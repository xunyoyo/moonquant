// Ported from QuantLib v1.44 test-suite/marketmodel_cms.cpp.
// Ported from QuantLib v1.44 test-suite/marketmodel_smm.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2006 Ferdinando Ametrano
// Copyright (C) 2006 Marco Bianchetti
// Copyright (C) 2006 Cristina Duminuco
// Copyright (C) 2006 StatPro Italia srl
// Copyright (C) 2007 Marco Bianchetti
// Copyright (C) 2007 Cristina Duminuco

///|
test "marketmodel_cms.cpp::testMultiStepCmSwapsAndSwaptions" {
  check_multistep_swap_repricing(constant_maturity=true)
}

///|
// The baseline exposes the concrete type's correlation accessors. Its trait
// implementation is package-private, so forward the four methods in this fixture.
priv struct SwapRepricingCorrelation {
  correlation : @correlations.TimeHomogeneousForwardCorrelation
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for SwapRepricingCorrelation with fn times(
  self,
) {
  self.correlation.times()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for SwapRepricingCorrelation with fn rate_times(
  self,
) {
  self.correlation.rate_times()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for SwapRepricingCorrelation with fn correlations(
  self,
) {
  self.correlation.correlations()
}

///|
impl @marketmodels.PiecewiseConstantCorrelation for SwapRepricingCorrelation with fn number_of_rates(
  self,
) {
  self.correlation.number_of_rates()
}

///|
fn check_multistep_swap_repricing(constant_maturity~ : Bool) -> Unit raise {
  let today = @time.Date::new(2020, 1, 15)
  let calendar = @time.Calendar::new(
    implementation=Some(@time.NullCalendar::new()),
  )
  let dates = @schedules.Schedule::new(
    today,
    today.add_period(@time.Period::new(10, Years)),
    @time.Period::from_frequency(Semiannual),
    calendar,
    Following,
    Following,
    Backward,
    false,
  ).dates()
  let day_counter = @daycounters.SimpleDayCounter::new()
  let rate_times : Array[Double] = []
  for i in 1..<dates.length() {
    rate_times.push(day_counter.year_fraction(today, dates[i]))
  }
  let n = rate_times.length() - 1
  let accruals = Array::makei(n, i => rate_times[i + 1] - rate_times[i])
  let forwards = Array::makei(n, i => 0.03 + 0.0010 * i.to_double())
  let displacement = 0.02
  let fixed_rate = 0.04
  let curve_state = @curvestates.LMMCurveState::new(rate_times[:])
  curve_state.set_on_forward_rates(forwards[:])
  let swap_rates = if constant_maturity {
    curve_state.cm_swap_rates_checked(n)
  } else {
    curve_state.coterminal_swap_rates_checked()
  }
  let discounts = Array::make(n + 1, 0.95)
  for i in 0..<n {
    discounts[i + 1] = discounts[i] / (1.0 + forwards[i] * accruals[i])
  }
  let market_vols = [
    0.15541283, 0.18719678, 0.20890740, 0.22318179, 0.23212717, 0.23731450, 0.23988649,
    0.24066384, 0.24023111, 0.23900189, 0.23726699, 0.23522952, 0.23303022, 0.23076564,
    0.22850101, 0.22627951, 0.22412881, 0.22206569, 0.22009939,
  ]
  let volatilities = Array::makei(n, i => {
    swap_rates[i] * market_vols[i] / (swap_rates[i] + displacement)
  })
  let swaps = @multistep.MultiStepCoterminalSwaps::new(
    rate_times,
    accruals,
    accruals,
    rate_times[1:].to_owned(),
    fixed_rate,
  )
  let payoff : &@instruments.StrikedTypePayoff = @instruments.PlainVanillaPayoff::new(
    Call,
    fixed_rate,
  )
  let swaptions = @multistep.MultiStepCoterminalSwaptions::new(
    rate_times,
    rate_times[:n].to_owned(),
    Array::make(n, payoff),
  )
  let product = @products.MultiProductComposite::new()
  @products.MarketModelComposite::add(product, swaps)
  @products.MarketModelComposite::add(product, swaptions)
  @products.MarketModelComposite::finalize(product)
  let evolution = @products.MarketModelComposite::evolution_checked(product)

  for model_name in ["flat", "abcd"] {
    for terminal in [true, false] {
      let numeraires = if terminal {
        let numeraires = @marketmodels.terminalMeasure(evolution)
        assert_true(@marketmodels.isInTerminalMeasure(evolution, numeraires[:]))
        numeraires
      } else {
        let numeraires = @marketmodels.moneyMarketMeasure(evolution)
        assert_true(
          @marketmodels.isInMoneyMarketMeasure(evolution, numeraires[:]),
        )
        numeraires
      }
      @marketmodels.checkCompatibility(evolution, numeraires[:])
      // Both v1.44 fixtures also construct these legacy models before selecting
      // the actual market model. The commented-out calibrated model used them.
      let _ = @libormarketmodels.LmExtLinearExponentialVolModel::new(
        rate_times[:n].to_owned(),
        0.5,
        0.6,
        0.1,
        0.1,
      )
      let _ = @libormarketmodels.LmLinearExponentialCorrelationModel::new(
        n, 0.5, 0.2,
      )
      let correlation_matrix = @correlations.exponentialCorrelations(
        rate_times[:],
        long_term_corr=0.5,
        beta=0.2,
      )
      let correlation : SwapRepricingCorrelation = {
        correlation: @correlations.TimeHomogeneousForwardCorrelation::new(
          correlation_matrix,
          rate_times[:],
        ),
      }
      let displacements = Array::make(n, displacement)
      let market_model = if model_name == "flat" {
        @market_models.FlatVol::new(
          volatilities, correlation, evolution, n, swap_rates, displacements,
        )
        as &@marketmodels.MarketModel
      } else {
        @market_models.AbcdVol::new(
          0.0, 0.0, 1.0, 1.0, volatilities, correlation, evolution, n, swap_rates,
          displacements,
        )
        as &@marketmodels.MarketModel
      }
      // The original skips the sole predictor-corrector evolver for a
      // nonterminal measure, after checking numeraires and building the model.
      if !@marketmodels.isInTerminalMeasure(evolution, numeraires[:]) {
        continue
      }
      let generator = @browniangenerators.SobolBrownianGeneratorFactory::new(
        Diagonal,
        seed=42UL,
      )
      let evolver = if constant_maturity {
        @evolvers.LogNormalCmSwapRatePc::new(
          n,
          market_model,
          generator,
          numeraires[:],
        )
        as &@marketmodels.MarketModelEvolver
      } else {
        @evolvers.LogNormalCotSwapRatePc::new(
          market_model,
          generator,
          numeraires[:],
        )
        as &@marketmodels.MarketModelEvolver
      }
      let engine = @marketmodels.AccountingEngine::new(
        evolver,
        product,
        discounts[numeraires[0]],
      )
      let stats : @statistics.GenericSequenceStatistics[
        @statistics.IncrementalStatistics,
      ] = @statistics.GenericSequenceStatistics::new(
        dimension=@marketmodels.MarketModelMultiProduct::number_of_products(
          product,
        ),
      )
      engine.multiplePathValues(stats, 32767)
      let prices = stats.mean()
      let errors = stats.errorEstimate()
      for i in 0..<n {
        let annuity = if constant_maturity {
          curve_state.cm_swap_annuity(i, i, n)
        } else {
          curve_state.coterminal_swap_annuity(i, i)
        }
        let swap = annuity * (swap_rates[i] - fixed_rate) * discounts[i]
        let swaption = @formulas.black_formula(
          Call,
          fixed_rate + displacement,
          swap_rates[i] + displacement,
          volatilities[i] * rate_times[i].sqrt(),
          discount=annuity * discounts[i],
        )
        let swap_error = ((prices[i] - swap) / errors[i]).abs()
        let swaption_error = ((prices[n + i] - swaption) / errors[n + i]).abs()
        assert_true(
          swap_error <= 0.5,
          msg="\{model_name} swap \{i}: \{swap_error} standard errors",
        )
        assert_true(
          swaption_error <= 2.0,
          msg="\{model_name} swaption \{i}: \{swaption_error} standard errors",
        )
      }
    }
  }
}
