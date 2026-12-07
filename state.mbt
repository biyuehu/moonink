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

///|
#derive(Eq, Debug)
pub(all) struct Choice {
  text : String
  index : Int32
  target_path : Path
  thread_at_generation : Thread
  tags : Array[String]
}

///|
pub(all) struct StoryState {
  output_stream : Array[RuntimeObject]
  evaluation_stack : Array[RuntimeObject]
  threads : Array[Thread]
  global_variables : Map[String, Value]
  visit_counts : Map[String, Int32]
  turn_indices : Map[String, Int32]
  current_choices : Array[Choice]
  current_tags : Array[String]
  mut current_turn_index : Int32
  mut diverted_pointer : Pointer?
  mut story_seed : Int32
  mut previous_random : Int32
  mut did_safe_exit : Bool
}

///|
pub fn StoryState::new() -> StoryState {
  let root_el : CallStackElement = {
    current_pointer: { path: Path::root(), index: 0, },
    in_expression_evaluation: false,
    temporary_variables: Map([]),
    push_type: Tunnel,
  }
  let main_thread : Thread = {
    callstack: [root_el],
    thread_index: 0,
    previous_pointer: Pointer::null(),
  }
  {
    output_stream: [],
    evaluation_stack: [],
    threads: [main_thread],
    global_variables: Map([]),
    visit_counts: Map([]),
    turn_indices: Map([]),
    current_choices: [],
    current_tags: [],
    current_turn_index: 0,
    diverted_pointer: None,
    story_seed: 0,
    previous_random: 0,
    did_safe_exit: false,
  }
}

///|
pub fn StoryState::current_thread(self : StoryState) -> Thread {
  self.threads[self.threads.length() - 1]
}

///|
pub fn StoryState::current_element(self : StoryState) -> CallStackElement {
  let t = self.current_thread()
  t.callstack[t.callstack.length() - 1]
}

///|
pub fn StoryState::current_pointer(self : StoryState) -> Pointer {
  self.current_element().current_pointer
}

///|
pub fn StoryState::set_current_pointer(
  self : StoryState,
  ptr : Pointer,
) -> Unit {
  self.current_element().current_pointer = ptr
}
