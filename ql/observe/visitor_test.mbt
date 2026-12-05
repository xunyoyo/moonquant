///|
priv struct NodeVisitor {
  visitor : @observe.Visitor[@observe.Node]
}

///|
impl @observe.AcyclicVisitor for NodeVisitor

///|
test "visitor forwards a node to the callback" {
  let visited : Array[@observe.Node] = []
  let visitor = {
    visitor: @observe.Visitor::new(fn(node) { visited.push(node) }),
  }
  let _ : &@observe.AcyclicVisitor = visitor
  let node = @observe.Node::new()
  visit_node(visitor.visitor, node)
  assert_eq(visited.length(), 1)
  assert_true(physical_equal(visited[0], node))
}

///|
fn visit_node(
  visitor : @observe.Visitor[@observe.Node],
  node : @observe.Node,
) -> Unit raise {
  (visitor.visit)(node)
}

///|
test "visitor forwards callback errors to its caller" {
  let visitor = @observe.Visitor::new(fn(_value : Int32) raise {
    @base.ql_fail("visitor failure")
  })
  let result : Result[Unit, Error] = Ok((visitor.visit)(42)) catch {
    error => Err(error)
  }
  assert_true(result is Err(@base.QlError::Failure("visitor failure")))
}

///|
priv suberror PricingError {
  MissingPrice(Int32)
}

///|
test "visitor propagates a downstream pricing error" {
  let visitor = @observe.Visitor::new(fn(value : Int32) raise {
    raise PricingError::MissingPrice(value)
  })
  let result : Result[Unit, Error] = Ok((visitor.visit)(42)) catch {
    error => Err(error)
  }
  assert_true(result is Err(PricingError::MissingPrice(42)))
}
