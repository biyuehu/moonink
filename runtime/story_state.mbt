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
