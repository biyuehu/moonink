///|
pub(all) struct Story {
  root_container : Container
  state : StoryState
}

///|
pub fn Story::from_json(json_str : String) -> Story raise InkError {
  let root_container = parse_ink_json(json_str)
  let state = StoryState::new()
  { root_container, state, }
}

///|
pub fn Story::can_continue(self : Story) -> Bool {
  !self.state.current_pointer().is_null() &&
  self.state.current_choices.length() == 0
}

///|
pub fn Story::current_choices(self : Story) -> Array[Choice] {
  self.state.current_choices
}

///|
pub fn Story::current_tags(self : Story) -> Array[String] {
  self.state.current_tags
}

///|
pub fn Story::continue_story(self : Story) -> String raise InkError {
  self.state.current_tags.clear()
  while !self.state.current_pointer().is_null() {
    self.step()
    if self.output_stream_ends_in_newline() && !self.next_is_glue() {
      break
    }
  }
  self.build_output_text()
}

///|
pub fn Story::continue_maximally(self : Story) -> String raise InkError {
  let sb = StringBuilder()
  while self.can_continue() {
    sb.write_string(self.continue_story())
  }
  sb.to_string()
}

///|
pub fn Story::choose_choice_index(
  self : Story,
  index : Int32,
) -> Unit raise InkError {
  if index < 0 || index >= self.state.current_choices.length() {
    raise InvalidChoiceIndex(index)
  }
  let choice = self.state.current_choices[index]
  self.state.current_choices.clear()
  self.state.threads.clear()
  self.state.threads.push(choice.thread_at_generation.clone())
  self.state.current_turn_index += 1
  let target_ptr = self.resolve_pointer_from_path(choice.target_path)
  self.state.set_current_pointer(target_ptr)
}

///|
pub fn Story::choose_path_string(
  self : Story,
  path : String,
) -> Unit raise InkError {
  self.state.current_choices.clear()
  let p = Path::from_string(path)
  let ptr = self.resolve_pointer_from_path(p)
  self.state.set_current_pointer(ptr)
}

///|
fn Story::resolve_pointer_from_path(
  self : Story,
  path : Path,
) -> Pointer raise InkError {
  let cur_path = self.state.current_pointer().path
  let abs_path = path.resolve(cur_path)
  match self.root_container.resolve_pointer(abs_path) {
    Some((container_path, _, idx)) => { path: container_path, index: idx, }
    None => raise InvalidPath("Cannot resolve path: " + path.to_string())
  }
}

///|
fn Story::get_container_at(
  self : Story,
  path : Path,
) -> Container raise InkError {
  match self.root_container.resolve_pointer(path) {
    Some((_, c, _)) => c
    None => raise InvalidPath("Cannot find container at: " + path.to_string())
  }
}

///|
fn Story::step(self : Story) -> Unit raise InkError {
  match self.state.diverted_pointer {
    Some(ptr) => {
      self.state.diverted_pointer = None
      self.state.set_current_pointer(ptr)
      self.record_visit(ptr)
    }
    None => ()
  }

  let ptr = self.state.current_pointer()
  if ptr.is_null() {
    return
  }

  let container = self.get_container_at(ptr.path)
  if ptr.index >= container.content.length() {
    // 退出当前容器，返回父容器的下一条指令
    self.exit_container(ptr)
    return
  }

  let obj = container.content[ptr.index]
  // 默认将指针前进一步
  self.state.set_current_pointer({ path: ptr.path, index: ptr.index + 1, })

  match obj {
    Container(sub) => {
      let sub_comp = match sub.name {
        Some(n) => PathComponent::Name(n)
        None => PathComponent::Index(ptr.index)
      }
      let sub_path = ptr.path.append(sub_comp)
      self.state.set_current_pointer({ path: sub_path, index: 0, })
    }
    Val(v) =>
      if self.state.current_element().in_expression_evaluation {
        self.state.evaluation_stack.push(Val(v))
      } else {
        self.state.output_stream.push(Val(v))
      }
    Glue => self.state.output_stream.push(Glue)
    Void => ()
    Tag(t) => self.state.current_tags.push(t)
    Divert(d) => {
      if d.is_conditional {
        match self.state.evaluation_stack.pop() {
          Some(Val(Bool(false))) | Some(Val(Int(0))) => return
          _ => ()
        }
      }
      if d.pushes_to_stack {
        let new_el : CallStackElement = {
          current_pointer: self.state.current_pointer(),
          in_expression_evaluation: false,
          temporary_variables: Map([]),
          push_type: d.stack_push_type,
        }
        self.state.current_thread().callstack.push(new_el)
      }
      if d.variable_divert_name is Some(vname) {
        match self.get_var(vname) {
          Some(DivertTarget(tp)) => {
            let target_ptr = self.resolve_pointer_from_path(tp)
            self.state.diverted_pointer = Some(target_ptr)
          }
          _ => raise RuntimeError("Variable is not a divert target: " + vname)
        }
      } else {
        match d.target_path {
          Some(tp) => {
            let target_ptr = self.resolve_pointer_from_path(tp)
            self.state.diverted_pointer = Some(target_ptr)
          }
          None => ()
        }
      }
    }
    ChoicePoint(cp) => {
      let mut show_choice = true
      if cp.has_condition {
        match self.state.evaluation_stack.pop() {
          Some(Val(Bool(false))) | Some(Val(Int(0))) => show_choice = false
          _ => ()
        }
      }
      let mut choice_only_str = ""
      let mut start_str = ""
      if cp.has_choice_only_content {
        match self.state.evaluation_stack.pop() {
          Some(Val(String(s))) => choice_only_str = s
          _ => ()
        }
      }
      if cp.has_start_content {
        match self.state.evaluation_stack.pop() {
          Some(Val(String(s))) => start_str = s
          _ => ()
        }
      }
      if show_choice {
        let abs_target = cp.path_on_choice.resolve(ptr.path)
        let choice : Choice = {
          text: start_str + choice_only_str,
          index: self.state.current_choices.length(),
          target_path: abs_target,
          thread_at_generation: self.state.current_thread().clone(),
          tags: [],
        }
        self.state.current_choices.push(choice)
      }
    }
    Control(cmd) =>
      match cmd {
        Done | End => self.state.set_current_pointer(Pointer::null())
        NoOp => ()
        EvalStart =>
          self.state.current_element().in_expression_evaluation = true
        EvalEnd => self.state.current_element().in_expression_evaluation = false
        EvalOutput =>
          match self.state.evaluation_stack.pop() {
            Some(v) => self.state.output_stream.push(v)
            None => ()
          }
        Duplicate => {
          let len = self.state.evaluation_stack.length()
          if len > 0 {
            self.state.evaluation_stack.push(
              self.state.evaluation_stack[len - 1],
            )
          }
        }
        PopEvaluatedValue => {
          let _ = self.state.evaluation_stack.pop()
        }
        PopFunction | PopTunnel => {
          let cs = self.state.current_thread().callstack
          if cs.length() > 1 {
            let _ = cs.pop()
          } else {
            self.state.set_current_pointer(Pointer::null())
          }
        }
        BeginString => {
          self.state.current_element().in_expression_evaluation = false
          self.state.output_stream.push(Control(BeginString))
        }
        EndString => {
          let parts : Array[String] = []
          while self.state.output_stream.length() > 0 {
            match self.state.output_stream.pop() {
              Some(Control(BeginString)) => break
              Some(Val(String(s))) => parts.push(s)
              Some(Val(Int(n))) => parts.push(n.to_string())
              Some(Val(Float(f))) => parts.push(f.to_string())
              Some(Val(Bool(b))) => parts.push(b.to_string())
              _ => ()
            }
          }
          let sb = StringBuilder()
          let mut i = parts.length() - 1
          while i >= 0 {
            sb.write_string(parts[i])
            i = i - 1
          }
          self.state.evaluation_stack.push(Val(String(sb.to_string())))
          self.state.current_element().in_expression_evaluation = true
        }
        ChoiceCount =>
          self.state.evaluation_stack.push(
            Val(Int(self.state.current_choices.length())),
          )
        Turns =>
          self.state.evaluation_stack.push(
            Val(Int(self.state.current_turn_index)),
          )
        TurnsSince =>
          match self.state.evaluation_stack.pop() {
            Some(Val(DivertTarget(tp))) => {
              let key = tp.resolve(ptr.path).to_string()
              let res = match self.state.turn_indices.get(key) {
                Some(t) => self.state.current_turn_index - t
                None => -1
              }
              self.state.evaluation_stack.push(Val(Int(res)))
            }
            _ => raise RuntimeError("Expected DivertTarget for TurnsSince")
          }
        ReadCount =>
          match self.state.evaluation_stack.pop() {
            Some(Val(DivertTarget(tp))) => {
              let key = tp.resolve(ptr.path).to_string()
              let cnt = match self.state.visit_counts.get(key) {
                Some(c) => c
                None => 0
              }
              self.state.evaluation_stack.push(Val(Int(cnt)))
            }
            _ => raise RuntimeError("Expected DivertTarget for ReadCount")
          }
        VisitIndex => {
          let key = ptr.path.to_string()
          let cnt = match self.state.visit_counts.get(key) {
            Some(c) => if c > 0 { c - 1 } else { 0 }
            None => 0
          }
          self.state.evaluation_stack.push(Val(Int(cnt)))
        }
        SeedRandom =>
          match self.state.evaluation_stack.pop() {
            Some(Val(Int(seed))) => {
              self.state.story_seed = seed
              self.state.previous_random = seed
              self.state.evaluation_stack.push(Void)
            }
            _ => raise RuntimeError("Expected Int seed for SeedRandom")
          }
        Random => {
          let max_val = match self.state.evaluation_stack.pop() {
            Some(Val(Int(m))) => m
            _ => raise RuntimeError("Expected Int max for Random")
          }
          let min_val = match self.state.evaluation_stack.pop() {
            Some(Val(Int(m))) => m
            _ => raise RuntimeError("Expected Int min for Random")
          }
          let next_r = self.next_random()
          let range = max_val - min_val + 1
          let res = if range > 0 {
            min_val + next_r.abs() % range
          } else {
            min_val
          }
          self.state.evaluation_stack.push(Val(Int(res)))
        }
        SequenceShuffleIndex => {
          let num_elems = match self.state.evaluation_stack.pop() {
            Some(Val(Int(n))) => n
            _ =>
              raise RuntimeError("Expected Int count for SequenceShuffleIndex")
          }
          let seq_idx = match self.state.evaluation_stack.pop() {
            Some(Val(Int(i))) => i
            _ =>
              raise RuntimeError("Expected Int index for SequenceShuffleIndex")
          }
          let next_r = self.next_random()
          let res = if num_elems > 0 {
            (next_r.abs() + seq_idx) % num_elems
          } else {
            0
          }
          self.state.evaluation_stack.push(Val(Int(res)))
        }
        _ => ()
      }
    NativeCall(fn_name) =>
      eval_native_call(fn_name, self.state.evaluation_stack)
    VarRef(name~, path_for_count~) =>
      match path_for_count {
        Some(p) => {
          let abs_p = p.resolve(ptr.path).to_string()
          let cnt = match self.state.visit_counts.get(abs_p) {
            Some(c) => c
            None => 0
          }
          self.state.evaluation_stack.push(Val(Int(cnt)))
        }
        None =>
          match self.get_var(name) {
            Some(v) => self.state.evaluation_stack.push(Val(v))
            None => raise RuntimeError("Undefined variable: " + name)
          }
      }
    VarAssign(name~, is_new_decl=_, is_global~) =>
      match self.state.evaluation_stack.pop() {
        Some(Val(v)) =>
          if is_global {
            self.state.global_variables[name] = v
          } else {
            self.state.current_element().temporary_variables[name] = v
          }
        _ => raise RuntimeError("Expected value on stack for VarAssign")
      }
  }
}

///|
fn Story::get_var(self : Story, name : String) -> Value? {
  match self.state.current_element().temporary_variables.get(name) {
    Some(v) => Some(v)
    None => self.state.global_variables.get(name)
  }
}

///|
fn Story::next_random(self : Story) -> Int32 {
  let next = (self.state.previous_random * 1664525 + 1013904223) & 0x7fffffff
  self.state.previous_random = next
  next
}

///|
fn Story::record_visit(self : Story, ptr : Pointer) -> Unit {
  if ptr.is_null() {
    return
  }
  match self.root_container.resolve_pointer(ptr.path) {
    Some((_, c, _)) => {
      let key = ptr.path.to_string()
      if c.visits_should_be_counted {
        let cur = match self.state.visit_counts.get(key) {
          Some(n) => n
          None => 0
        }
        self.state.visit_counts[key] = cur + 1
      }
      if c.turn_index_should_be_counted {
        self.state.turn_indices[key] = self.state.current_turn_index
      }
    }
    None => ()
  }
}

///|
fn Story::exit_container(self : Story, ptr : Pointer) -> Unit {
  let comps = ptr.path.components
  if comps.length() == 0 {
    self.state.set_current_pointer(Pointer::null())
    return
  }
  let parent_comps : Array[PathComponent] = []
  for i = 0; i < comps.length() - 1; i = i + 1 {
    parent_comps.push(comps[i])
  }
  let parent_path : Path = { components: parent_comps, is_relative: false, }
  let next_idx = match comps[comps.length() - 1] {
    Index(idx) => idx + 1
    Name(_) =>
      // 命名容器通常通过 Divert 进入，若自然流出则视为结束
      match self.root_container.resolve_pointer(parent_path) {
        Some((_, pc, _)) => pc.content.length()
        None => 0
      }
    Parent => 0
  }
  self.state.set_current_pointer({ path: parent_path, index: next_idx, })
}

///|
fn Story::next_is_glue(self : Story) -> Bool {
  let ptr = self.state.current_pointer()
  if ptr.is_null() {
    return false
  }
  match self.root_container.resolve_pointer(ptr.path) {
    Some((_, c, _)) =>
      if ptr.index < c.content.length() {
        match c.content[ptr.index] {
          Glue => true
          _ => false
        }
      } else {
        false
      }
    None => false
  }
}

///|
fn Story::output_stream_ends_in_newline(self : Story) -> Bool {
  let len = self.state.output_stream.length()
  if len == 0 {
    return false
  }
  let mut i = len - 1
  while i >= 0 {
    match self.state.output_stream[i] {
      Val(String(s)) =>
        if s == "\n" {
          return true
        } else if is_whitespace_only(s) {
          i = i - 1
        } else {
          return false
        }
      Glue => return false
      _ => return false
    }
  }
  false
}

///|
fn is_whitespace_only(s : String) -> Bool {
  for c in s {
    if c != ' ' && c != '\t' {
      return false
    }
  }
  true
}

///|
fn Story::build_output_text(self : Story) -> String {
  // 处理 Glue：清理 Glue 前后的纯空白与换行符
  let raw = self.state.output_stream
  let cleaned : Array[String] = []
  let len = raw.length()
  let mut i = 0
  while i < len {
    match raw[i] {
      Glue => {
        // 向后清理 cleaned 中的空白和换行
        while cleaned.length() > 0 {
          let last = cleaned[cleaned.length() - 1]
          if last == "\n" || is_whitespace_only(last) {
            let _ = cleaned.pop()
          } else {
            break
          }
        }
        // 向前跳过 raw 中的空白和换行
        i = i + 1
        while i < len {
          match raw[i] {
            Val(String(s)) =>
              if s == "\n" || is_whitespace_only(s) {
                i = i + 1
              } else {
                break
              }
            Glue => i = i + 1
            _ => break
          }
        }
        continue
      }
      Val(String(s)) => cleaned.push(s)
      Val(Int(n)) => cleaned.push(n.to_string())
      Val(Float(f)) => cleaned.push(f.to_string())
      Val(Bool(b)) => cleaned.push(b.to_string())
      _ => ()
    }
    i = i + 1
  }
  self.state.output_stream.clear()
  let sb = StringBuilder()
  for s in cleaned {
    sb.write_string(s)
  }
  sb.to_string()
}
