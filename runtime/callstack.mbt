///|
#derive(Eq, Debug)
pub(all) struct CallStackElement {
  mut current_pointer : Pointer
  mut in_expression_evaluation : Bool
  temporary_variables : Map[String, Value]
  push_type : PushPopType
}

///|
pub fn CallStackElement::clone(self : CallStackElement) -> CallStackElement {
  let temps : Map[String, Value] = Map([])
  for k, v in self.temporary_variables {
    temps[k] = v
  }
  {
    current_pointer: self.current_pointer,
    in_expression_evaluation: self.in_expression_evaluation,
    temporary_variables: temps,
    push_type: self.push_type,
  }
}

///|
#derive(Eq, Debug)
pub(all) struct Thread {
  callstack : Array[CallStackElement]
  thread_index : Int32
  mut previous_pointer : Pointer
}

///|
pub fn Thread::clone(self : Thread) -> Thread {
  let cs : Array[CallStackElement] = []
  for el in self.callstack {
    cs.push(el.clone())
  }
  {
    callstack: cs,
    thread_index: self.thread_index,
    previous_pointer: self.previous_pointer,
  }
}
