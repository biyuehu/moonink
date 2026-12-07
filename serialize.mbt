///|
fn value_to_json(v : Value) -> Json {
  match v {
    Int(i) => Json::number(i.to_double())
    Float(f) => Json::number(f)
    String(s) => Json::string("^" + s)
    Bool(b) => Json::boolean(b)
    DivertTarget(p) => Json::object({ "^->": Json::string(p.to_string()) })
    VariablePointer(n, ci) =>
      Json::object({
        "^var": Json::string(n),
        "ci": Json::number(ci.to_double()),
      })
  }
}

///|
fn json_to_value(j : Json) -> Value raise InkError {
  match j {
    Number(n, repr~) =>
      match repr {
        Some(r) =>
          if r.contains(".") || r.contains("e") || r.contains("E") {
            Float(n)
          } else {
            Int(n.to_int())
          }
        None => Int(n.to_int())
      }
    String(s) =>
      if s.length() > 0 && s[0] == '^' {
        String(s[1:].to_owned())
      } else {
        String(s)
      }
    True => Bool(true)
    False => Bool(false)
    Object(obj) =>
      match obj.get("^->") {
        Some(String(p)) => DivertTarget(Path::from_string(p))
        _ =>
          match obj.get("^var") {
            Some(String(n)) => {
              let ci = match obj.get("ci") {
                Some(Number(c, ..)) => c.to_int()
                _ => 0
              }
              VariablePointer(n, ci)
            }
            _ => raise InvalidState("Invalid serialized Value object")
          }
      }
    _ => raise InvalidState("Invalid serialized Value")
  }
}

///|
fn pointer_to_json(p : Pointer) -> Json {
  if p.is_null() {
    Json::null()
  } else {
    Json::object({
      "path": Json::string(p.path.to_string()),
      "index": Json::number(p.index.to_double()),
    })
  }
}

///|
fn json_to_pointer(j : Json) -> Pointer raise InkError {
  match j {
    Null => Pointer::null()
    Object(obj) => {
      let path = match obj.get("path") {
        Some(String(s)) => Path::from_string(s)
        _ => raise InvalidState("Missing pointer path")
      }
      let index = match obj.get("index") {
        Some(Number(n, ..)) => n.to_int()
        _ => raise InvalidState("Missing pointer index")
      }
      { path, index, }
    }
    _ => raise InvalidState("Invalid pointer json")
  }
}

///|
fn thread_to_json(t : Thread) -> Json {
  let cs : Array[Json] = []
  for el in t.callstack {
    let temps : Map[String, Json] = Map([])
    for k, v in el.temporary_variables {
      temps[k] = value_to_json(v)
    }
    let pt = match el.push_type {
      Tunnel => 0
      Function => 1
      FunctionEvaluationFromGame => 2
    }
    cs.push(
      Json::object({
        "ptr": pointer_to_json(el.current_pointer),
        "inEval": Json::boolean(el.in_expression_evaluation),
        "temps": Json::object(temps),
        "type": Json::number(pt.to_double()),
      }),
    )
  }
  Json::object({
    "callstack": Json::array(cs),
    "threadIndex": Json::number(t.thread_index.to_double()),
    "previousPointer": pointer_to_json(t.previous_pointer),
  })
}

///|
fn json_to_thread(j : Json) -> Thread raise InkError {
  match j {
    Object(obj) => {
      let cs : Array[CallStackElement] = []
      match obj.get("callstack") {
        Some(Array(arr)) =>
          for item in arr {
            match item {
              Object(el_obj) => {
                let ptr = match el_obj.get("ptr") {
                  Some(p) => json_to_pointer(p)
                  None => Pointer::null()
                }
                let in_eval = match el_obj.get("inEval") {
                  Some(True) => true
                  _ => false
                }
                let temps : Map[String, Value] = Map([])
                match el_obj.get("temps") {
                  Some(Object(tobj)) =>
                    for k, v in tobj {
                      temps[k] = json_to_value(v)
                    }
                  _ => ()
                }
                let push_type = match el_obj.get("type") {
                  Some(Number(n, ..)) =>
                    match n.to_int() {
                      1 => PushPopType::Function
                      2 => PushPopType::FunctionEvaluationFromGame
                      _ => PushPopType::Tunnel
                    }
                  _ => PushPopType::Tunnel
                }
                cs.push({
                  current_pointer: ptr,
                  in_expression_evaluation: in_eval,
                  temporary_variables: temps,
                  push_type,
                })
              }
              _ => raise InvalidState("Invalid callstack element")
            }
          }
        _ => raise InvalidState("Missing callstack")
      }
      let thread_index = match obj.get("threadIndex") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      let previous_pointer = match obj.get("previousPointer") {
        Some(p) => json_to_pointer(p)
        None => Pointer::null()
      }
      { callstack: cs, thread_index, previous_pointer, }
    }
    _ => raise InvalidState("Invalid thread json")
  }
}

///|
pub fn Story::save_state_json(self : Story) -> String {
  let globals : Map[String, Json] = Map([])
  for k, v in self.state.global_variables {
    globals[k] = value_to_json(v)
  }
  let visits : Map[String, Json] = Map([])
  for k, v in self.state.visit_counts {
    visits[k] = Json::number(v.to_double())
  }
  let turns : Map[String, Json] = Map([])
  for k, v in self.state.turn_indices {
    turns[k] = Json::number(v.to_double())
  }
  let threads : Array[Json] = []
  for t in self.state.threads {
    threads.push(thread_to_json(t))
  }
  let choices : Array[Json] = []
  for c in self.state.current_choices {
    let tags : Array[Json] = []
    for tg in c.tags {
      tags.push(Json::string(tg))
    }
    choices.push(
      Json::object({
        "text": Json::string(c.text),
        "index": Json::number(c.index.to_double()),
        "targetPath": Json::string(c.target_path.to_string()),
        "thread": thread_to_json(c.thread_at_generation),
        "tags": Json::array(tags),
      }),
    )
  }
  let root = Json::object({
    "currentTurnIndex": Json::number(self.state.current_turn_index.to_double()),
    "storySeed": Json::number(self.state.story_seed.to_double()),
    "previousRandom": Json::number(self.state.previous_random.to_double()),
    "globals": Json::object(globals),
    "visitCounts": Json::object(visits),
    "turnIndices": Json::object(turns),
    "threads": Json::array(threads),
    "currentChoices": Json::array(choices),
  })
  root.stringify()
}

///|
pub fn Story::load_state_json(
  self : Story,
  state_json : String,
) -> Unit raise InkError {
  let json = @json.parse(state_json) catch {
    e => raise InvalidState("State JSON parse error: " + e.to_string())
  }
  match json {
    Object(obj) => {
      self.state.current_turn_index = match obj.get("currentTurnIndex") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      self.state.story_seed = match obj.get("storySeed") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      self.state.previous_random = match obj.get("previousRandom") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      self.state.global_variables.clear()
      match obj.get("globals") {
        Some(Object(gobj)) =>
          for k, v in gobj {
            self.state.global_variables[k] = json_to_value(v)
          }
        _ => ()
      }
      self.state.visit_counts.clear()
      match obj.get("visitCounts") {
        Some(Object(vobj)) =>
          for k, v in vobj {
            match v {
              Number(n, ..) => self.state.visit_counts[k] = n.to_int()
              _ => ()
            }
          }
        _ => ()
      }
      self.state.turn_indices.clear()
      match obj.get("turnIndices") {
        Some(Object(tobj)) =>
          for k, v in tobj {
            match v {
              Number(n, ..) => self.state.turn_indices[k] = n.to_int()
              _ => ()
            }
          }
        _ => ()
      }
      self.state.threads.clear()
      match obj.get("threads") {
        Some(Array(tarr)) =>
          for t in tarr {
            self.state.threads.push(json_to_thread(t))
          }
        _ => ()
      }
      self.state.current_choices.clear()
      match obj.get("currentChoices") {
        Some(Array(carr)) =>
          for c in carr {
            match c {
              Object(cobj) => {
                let text = match cobj.get("text") {
                  Some(String(s)) => s
                  _ => ""
                }
                let index = match cobj.get("index") {
                  Some(Number(n, ..)) => n.to_int()
                  _ => 0
                }
                let target_path = match cobj.get("targetPath") {
                  Some(String(s)) => Path::from_string(s)
                  _ => Path::root()
                }
                let thread_at_generation = match cobj.get("thread") {
                  Some(t) => json_to_thread(t)
                  None => raise InvalidState("Missing choice thread")
                }
                let tags : Array[String] = []
                match cobj.get("tags") {
                  Some(Array(tarr)) =>
                    for tg in tarr {
                      match tg {
                        String(s) => tags.push(s)
                        _ => ()
                      }
                    }
                  _ => ()
                }
                self.state.current_choices.push({
                  text,
                  index,
                  target_path,
                  thread_at_generation,
                  tags,
                })
              }
              _ => ()
            }
          }
        _ => ()
      }
    }
    _ => raise InvalidState("State JSON must be an object")
  }
}
