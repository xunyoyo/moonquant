// Ported from QuantLib v1.44 test-suite/quotes.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.
// Copyright (C) 2003 RiskMap srl

///|
fn add10(x : Double) -> Double raise {
  x + 10.0
}

///|
fn mul10(x : Double) -> Double raise {
  x * 10.0
}

///|
fn sub10(x : Double) -> Double raise {
  x - 10.0
}

///|
fn add(x : Double, y : Double) -> Double raise {
  x + y
}

///|
fn mul(x : Double, y : Double) -> Double raise {
  x * y
}

///|
fn sub(x : Double, y : Double) -> Double raise {
  x - y
}

///|
fn add_all(values : @linear_algebra.QlArray) -> Double raise {
  let mut total = 0.0
  for value in values.iter() {
    total += value
  }
  total
}

///|
fn mul_all(values : @linear_algebra.QlArray) -> Double raise {
  let mut total = 1.0
  for value in values.iter() {
    total *= value
  }
  total
}

///|
fn quote_handle(quote : &@quotes.Quote) -> @observe.Handle[&@quotes.Quote] {
  @quotes.quote_handle(quote)
}

///|
test "quotes.cpp::testObservable" {
  let quote = @quotes.SimpleQuote::new(Some(0.0))
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(quote))
  let previous = observer.verify()
  quote.set_value(3.14)
  assert_true(observer.verify() > previous)
}

///|
test "quotes.cpp::testObservableHandle" {
  let first = @quotes.SimpleQuote::new(Some(0.0))
  let handle = quote_handle(first)
  let observer = @observe.Node::new()
  observer.register_with(@observe.Observable::node(handle))
  let previous = observer.verify()
  first.set_value(3.14)
  assert_true(observer.verify() > previous)

  let previous = observer.verify()
  let second = @quotes.SimpleQuote::new(Some(0.0))
  handle.link_to(Some(second))
  assert_true(observer.verify() > previous)
}

///|
test "quotes.cpp::testDerived" {
  let functions : Array[(Double) -> Double raise] = [add10, mul10, sub10]
  let values : Array[Double] = [12.0, 23.0, 34.0]
  let quote = @quotes.SimpleQuote::new(None)
  let handle = quote_handle(quote)
  for transform in functions {
    let derived = @quotes.DerivedQuote::new(handle, transform)
    for value in values {
      quote.set_value(value)
      let actual = derived.value()
      let expected = transform(value)
      assert_true((actual - expected).abs() <= 1.0e-10)
    }
  }
}

///|
test "quotes.cpp::testComposite" {
  let functions : Array[(Double, Double) -> Double raise] = [add, mul, sub]
  let values : Array[Double] = [12.0, 23.0, 34.0]
  let first = @quotes.SimpleQuote::new(None)
  let second = @quotes.SimpleQuote::new(None)
  let first_handle = quote_handle(first)
  let second_handle = quote_handle(second)
  for combine in functions {
    let composite = @quotes.CompositeQuote::new(
      first_handle, second_handle, combine,
    )
    for value in values {
      first.set_value(value)
      second.set_value(value + 1.0)
      let actual = composite.value()
      let expected = combine(value, value + 1.0)
      assert_true((actual - expected).abs() <= 1.0e-10)
    }
  }
}

///|
test "quotes.cpp::testMultiComposite" {
  let functions : Array[(@linear_algebra.QlArray) -> Double raise] = [
    add_all,
    mul_all,
    fn(values) { values.norm2() },
  ]
  for combine in functions {
    let quotes : Array[@quotes.SimpleQuote] = []
    let handles : Array[@observe.Handle[&@quotes.Quote]] = []
    for i in 0..<3 {
      let quote = @quotes.SimpleQuote::new(Some((i + 1).to_double()))
      quotes.push(quote)
      handles.push(quote_handle(quote))
      let composite = @quotes.MultiCompositeQuote::new(handles[:], combine)
      for j in 0..<=i {
        quotes[j].set_value((j * 10 + 1).to_double())
        let args = @linear_algebra.QlArray::new(quotes.length())
        for k, input in quotes {
          args[k] = @quotes.Quote::value(input)
        }
        let actual = composite.value()
        let expected = combine(args)
        assert_true((actual - expected).abs() <= 1.0e-10)
        for k, input in quotes {
          assert_eq(composite.input_value(k), @quotes.Quote::value(input))
        }
      }
    }
  }
}

///|
test "quotes.cpp::testForwardValueQuoteAndImpliedStdevQuote" {
  @observe.with_saved_settings(fn() raise {
    let evaluation_date = @time.Date::new(2023, 9, 15)
    @observe.Settings::set(evaluation_date=Some(evaluation_date))
    let forward_rate = 0.05
    let day_counter = @daycounters.ActualActual::new(
      @daycounters.ActualActualConvention::ISDA,
    ).to_day_counter()
    let calendar = @time.Calendar::new(
      implementation=Some(@calendars.TARGET::new()),
    )
    let forward_quote = @quotes.SimpleQuote::new(Some(forward_rate))
    let forward_handle = quote_handle(forward_quote)
    let curve = @yield.FlatForward::new(
      evaluation_date,
      forward_handle,
      day_counter~,
    )
    let curve_handle = @observe.Handle::new(fn(
      curve : &@yield.YieldTermStructure,
    ) {
      @observe.Observable::node(curve)
    })
    curve_handle.link_to(Some(curve))
    let tenor = @time.Period::new(1, @time.Years)
    let euribor = @ibor.Euribor::new(tenor, forwarding=curve_handle).as_ibor_index()
    let index : &@curvebase.Index = euribor
    let fixing_date = calendar.advance_period(evaluation_date, tenor)
    let forward_value_quote = @quotes.ForwardValueQuote::new(index, fixing_date)
    let forward_value = forward_value_quote.value()
    let index_rate : &@indexes.InterestRateIndex = euribor
    let expected_forward_value = @indexes.InterestRateIndex::fixing(
      index_rate,
      fixing_date,
      forecast_todays_fixing=true,
    )
    assert_true((forward_value - expected_forward_value).abs() <= 1.0e-15)

    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(forward_value_quote))
    let previous = observer.verify()
    forward_quote.set_value(0.04)
    assert_true(observer.verify() > previous)
    let forward_value = forward_value_quote.value()
    let expected_forward_value = @indexes.InterestRateIndex::fixing(
      index_rate,
      fixing_date,
      forecast_todays_fixing=true,
    )
    assert_true((forward_value - expected_forward_value).abs() <= 1.0e-15)

    let price = 0.02
    let strike = 0.04
    let guess = 0.15
    let accuracy = 1.0e-6
    let option_type = @valuation.OptionType::Call
    let price_quote = @quotes.SimpleQuote::new(Some(price))
    let implied = ImpliedStdDevQuote::new(
      option_type,
      forward_handle,
      quote_handle(price_quote),
      strike,
      guess,
      accuracy~,
    )
    let implied_value = implied.value()
    let expected_implied = @formulas.black_formula_implied_std_dev(
      option_type,
      strike,
      @quotes.Quote::value(forward_quote),
      price,
      discount=1.0,
      displacement=0.0,
      guess~,
      accuracy=1.0e-6,
    )
    assert_true((implied_value - expected_implied).abs() <= 1.0e-15)

    let observer = @observe.Node::new()
    observer.register_with(@observe.Observable::node(implied))
    let previous = observer.verify()
    forward_quote.set_value(0.05)
    assert_true(observer.verify() > previous)
    ignore(implied.value())
    let _ = observer.verify()
    ignore(implied.value())
    let previous = observer.verify()
    price_quote.set_value(0.11)
    assert_true(observer.verify() > previous)
  })
}
