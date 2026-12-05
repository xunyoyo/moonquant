///|
test "PrimeNumbers extends its cache in order" {
  assert_eq(@math.PrimeNumbers::get(0), 2UL)
  assert_eq(@math.PrimeNumbers::get(14), 47UL)
  assert_eq(@math.PrimeNumbers::get(15), 53UL)
  assert_eq(@math.PrimeNumbers::get(99), 541UL)
}
