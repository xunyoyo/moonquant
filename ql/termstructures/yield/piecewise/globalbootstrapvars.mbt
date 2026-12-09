// Ported from QuantLib v1.44 ql/termstructures/globalbootstrapvars.hpp.
// Ported from QuantLib v1.44 ql/termstructures/globalbootstrapvars.cpp.
// Original copyright notices retained below. See THIRD_PARTY_NOTICES.md.

///|
/// Optimizes simple quote values alongside a global bootstrap.
pub struct SimpleQuoteVariables {
  priv quotes : Array[@quotes.SimpleQuote]
  priv initial_guesses : Array[Double]
  priv lower_bounds : Array[Double]
}

///|
/// Creates variable transforms for the supplied quotes.
pub fn SimpleQuoteVariables::new(
  quotes : Array[@quotes.SimpleQuote],
  initial_guesses? : Array[Double],
  lower_bounds? : Array[Double],
) -> SimpleQuoteVariables raise @base.QlError {
  let initial_guesses = initial_guesses.unwrap_or([])
  let lower_bounds = lower_bounds.unwrap_or([])
  @base.ql_require(
    initial_guesses.length() <= quotes.length(),
    "too many initialGuesses",
  )
  @base.ql_require(
    lower_bounds.length() <= quotes.length(),
    "too many lowerBounds",
  )
  {
    quotes: quotes.copy(),
    initial_guesses: initial_guesses.copy(),
    lower_bounds: lower_bounds.copy(),
  }
}

///|
/// Converts quote values to optimizer coordinates, optionally initializing
/// quotes from the configured guesses.
pub impl AdditionalBootstrapVariables for SimpleQuoteVariables with fn initialize(
  self,
  valid_data,
) raise {
  let guesses = Array::make(self.quotes.length(), 0.0)
  for i in 0..<self.quotes.length() {
    let guess = if valid_data {
      @quotes.Quote::value(self.quotes[i])
    } else {
      let value = if i < self.initial_guesses.length() {
        self.initial_guesses[i]
      } else {
        0.0
      }
      self.quotes[i].set_value(value)
      value
    }
    guesses[i] = self.transform_inverse(guess, i)
  }
  guesses
}

///|
/// Updates quote values from optimizer coordinates.
pub impl AdditionalBootstrapVariables for SimpleQuoteVariables with fn update(
  self,
  x,
) raise {
  for i in 0..<x.length() {
    self.quotes[i].set_value(self.transform_direct(x[i], i))
  }
}

///|
fn SimpleQuoteVariables::transform_direct(
  self : SimpleQuoteVariables,
  x : Double,
  i : Int32,
) -> Double {
  let lower_bound = self.lower_bound(i)
  if @base.is_null(lower_bound) {
    x
  } else {
    @math.exp(x) + lower_bound
  }
}

///|
fn SimpleQuoteVariables::transform_inverse(
  self : SimpleQuoteVariables,
  x : Double,
  i : Int32,
) -> Double {
  let lower_bound = self.lower_bound(i)
  if @base.is_null(lower_bound) {
    x
  } else {
    @math.ln(x - lower_bound)
  }
}

///|
fn SimpleQuoteVariables::lower_bound(
  self : SimpleQuoteVariables,
  i : Int32,
) -> Double {
  if i < self.lower_bounds.length() {
    self.lower_bounds[i]
  } else {
    @base.null()
  }
}
