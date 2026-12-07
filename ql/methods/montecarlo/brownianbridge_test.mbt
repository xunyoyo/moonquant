///|
test "BrownianBridge transform keeps unused output capacity" {
  let bridge = BrownianBridge::new(1)
  let output = [0.0, 99.0]
  bridge.transform([2.0], output)
  assert_eq(output[0], 2.0)
  assert_eq(output[1], 99.0)
}
