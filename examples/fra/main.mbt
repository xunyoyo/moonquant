// Port of QuantLib v1.44 Examples/FRA/FRA.cpp (Copyright (C) 2006 Allen Kuo).
// See THIRD_PARTY_NOTICES.md for the QuantLib license.
//
// The example bootstraps a discount curve from Euribor 3M FRA quotes, prices
// five forward-rate agreements on it (all NPVs must be zero), and then shifts
// every quote up by 100 bp and prices the same FRAs again (all NPVs must be
// positive).  Section comments below name the matching blocks of FRA.cpp.

///|
/// One printed FRA block (a pair of rows in FRA.cpp's output).
struct FraRow {
  months_to_start : Int32
  strike : Double
  forward_rate : @curvebase.InterestRate
  market_quote : Double
  amount : Double
  npv : Double
}

///|
/// Everything FRA.cpp prints, in numeric form.
#warnings("-unused_field")
struct FraResult {
  today : @time.Date
  settlement : @time.Date
  before_shift : Array[FraRow]
  after_shift : Array[FraRow]
  // Bootstrapped (date, discount factor) nodes; FRA.cpp does not print these,
  // they are kept for the tests and REFERENCE.md.
  nodes_before_shift : Array[(@time.Date, Double)]
  nodes_after_shift : Array[(@time.Date, Double)]
}

///|
/// Quote shift of the second part of FRA.cpp (`BpsShift`, 100 bp).
let bps_shift : Double = 0.01

///|
/// FRA.cpp `monthsToStart[]`.
let months_to_start : Array[Int32] = [1, 2, 3, 6, 9]

///|
/// FRA.cpp `threeMonthFraQuote[]`, indexed by months to start.
fn base_quote(months : Int32) -> Double {
  match months {
    1 => 0.030
    2 => 0.031
    3 => 0.032
    6 => 0.033
    _ => 0.034 // 9
  }
}

///|
/// Builds the market, bootstraps the curve and prices both FRA blocks.
fn compute() -> FraResult raise {
  // MARKET DATA
  let euribor_term_structure : @observe.Handle[&@yield.YieldTermStructure] = @observe.Handle::new(
    @observe.Observable::node,
  )
  let euribor3m = @ibor.Euribor3M::new(forwarding=euribor_term_structure)
  let index = euribor3m.as_ibor_index()
  let todays_date = @time.Date::new(2006, 5, 23)
  @observe.Settings::set(evaluation_date=Some(todays_date))
  let calendar = @curvebase.Index::fixing_calendar(index)
  let fixing_days = @indexes.InterestRateIndex::fixing_days(index)
  let settlement_date = calendar.advance(todays_date, fixing_days, @time.Days)

  // QUOTES: one SimpleQuote per FRA, so the shift below can change them
  let quote_months = months_to_start
  let quotes = quote_months.map(m => {
    @quotes.SimpleQuote::new(Some(base_quote(m)))
  })

  // RATE HELPERS
  let fra_day_counter = @indexes.InterestRateIndex::day_counter(index)
  let convention = index.business_day_convention()
  let end_of_month = index.end_of_month()
  let fra_instruments : Array[&@termstructures.BootstrapHelper] = []
  for i in 0..<quote_months.length() {
    let m = quote_months[i]
    fra_instruments.push(
      @helpers.FraRateHelper::new_months(
        @quotes.ExistingHandle(@quotes.quote_handle(quotes[i])),
        m,
        m + 3,
        fixing_days,
        calendar,
        convention,
        end_of_month,
        fra_day_counter,
      ),
    )
  }

  // CURVE BUILDING: PiecewiseYieldCurve<Discount, LogLinear>.
  // ActualActual::ISDA ensures that 30 years is 30.0
  let term_structure_day_counter = @daycounters.ActualActual::new(
    @daycounters.ActualActualConvention::ISDA,
  ).to_day_counter()
  let fra_term_structure = @piecewise.PiecewiseYieldCurve::new(
    settlement_date,
    fra_instruments,
    term_structure_day_counter,
    traits=@piecewise.Discount,
    interpolator=@piecewise.StandardBootstrapInterpolator::LogLinear,
  )
  euribor_term_structure.link_to(Some(fra_term_structure))

  // CONSTRUCT FRAs
  let price = (shift : Double) => {
    let rows : Array[FraRow] = []
    for m in months_to_start {
      let fra_value_date = calendar.advance(
        settlement_date,
        m,
        @time.Months,
        convention~,
      )
      let strike = base_quote(m)
      let fra = @forwards.ForwardRateAgreement::new(
        index,
        fra_value_date,
        @valuation.Long,
        strike,
        100.0,
      )
      rows.push({
        months_to_start: m,
        strike,
        forward_rate: fra.forward_rate(),
        market_quote: base_quote(m) + shift,
        amount: fra.amount(),
        npv: @valuation.Instrument::npv(fra),
      })
    }
    rows
  }
  let before_shift = price(0.0)
  let nodes_before_shift = fra_term_structure.nodes()

  // Now take a 100 basis-point upward shift in FRA quotes.  The curve
  // re-bootstraps itself through the quote observers.
  for i in 0..<quote_months.length() {
    quotes[i].set_value(base_quote(quote_months[i]) + bps_shift)
  }
  let after_shift = price(bps_shift)
  {
    today: todays_date,
    settlement: settlement_date,
    before_shift,
    after_shift,
    nodes_before_shift,
    nodes_after_shift: fra_term_structure.nodes(),
  }
}

///|
fn print_rows(
  rows : Array[FraRow],
  title : String,
  sign_hint : String,
) -> Unit raise {
  for r in rows {
    println("\{title}\{r.months_to_start}")
    println("strike FRA rate: \{fmt_rate(r.strike)}")
    println("FRA 3m forward rate: \{fmt_interest_rate(r.forward_rate)}")
    println("FRA market quote: \{fmt_rate(r.market_quote)}")
    println("FRA amount [should be \{sign_hint}]: \{fmt_g(r.amount)}")
    println("FRA NPV [should be \{sign_hint}]: \{fmt_g(r.npv)}")
    println("")
  }
}

///|
fn run() -> Unit raise {
  let res = compute()
  println("")
  println("Today: \{res.today.weekday()}, \{res.today}")
  println("Settlement date: \{res.settlement.weekday()}, \{res.settlement}")
  println("")
  println("Test FRA construction, NPV calculation, and FRA purchase")
  println("")
  print_rows(res.before_shift, "3m Term FRA, Months to Start: ", "zero")
  println("")
  println("")
  println(
    "Now take a 100 basis-point upward shift in FRA quotes and examine NPV",
  )
  println("")
  // The shifted block prints the strike at the original level (quote - shift)
  print_rows(
    res.after_shift,
    "3m Term FRA, 100 notional, Months to Start = ",
    "positive",
  )
}

///|
fn main {
  run() catch {
    e => println("error: \{e}")
  }
}
