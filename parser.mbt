///|
pub fn parse_ink_json(json_str : String) -> Container raise InkError {
  let json = @json.parse(json_str) catch {
    e => raise InvalidJson("JSON parse error: " + e.to_string())
  }
  match json {
    Object(root_obj) => {
      match root_obj.get("inkVersion") {
        Some(Number(ver, ..)) => {
          let v = ver.to_int()
          if v < 19 || v > 21 {
            raise UnsupportedVersion(v)
          }
        }
        _ => raise InvalidJson("Missing or invalid inkVersion")
      }
      match root_obj.get("root") {
        Some(Array(arr)) => parse_container(arr, None)
        _ => raise InvalidJson("Missing or invalid root array")
      }
    }
    _ => raise InvalidJson("Top-level ink.json must be an object")
  }
}

///|
fn parse_container(
  arr : Array[Json],
  default_name : String?,
) -> Container raise InkError {
  let len = arr.length()
  let mut content_len = len
  let mut name = default_name
  let mut visits_should_be_counted = false
  let mut turn_index_should_be_counted = false
  let mut counting_at_start_only = false
  let named_content : Map[String, Container] = Map::new()

  if len > 0 {
    match arr[len - 1] {
      Null => content_len = len - 1
      Object(meta) => {
        content_len = len - 1
        for k, v in meta {
          if k == "#f" {
            match v {
              Number(flags_num, ..) => {
                let flags = flags_num.to_int()
                visits_should_be_counted = (flags & 0x1) != 0
                turn_index_should_be_counted = (flags & 0x2) != 0
                counting_at_start_only = (flags & 0x4) != 0
              }
              _ => ()
            }
          } else if k == "#n" {
            match v {
              String(n) => name = Some(n)
              _ => ()
            }
          } else {
            match v {
              Array(sub_arr) => {
                let sub = parse_container(sub_arr, Some(k))
                named_content[k] = sub
              }
              _ => ()
            }
          }
        }
      }
      _ => ()
    }
  }

  let content : Array[RuntimeObject] = []
  for i = 0; i < content_len; i = i + 1 {
    let obj = parse_runtime_object(arr[i])
    match obj {
      Container(c) =>
        match c.name {
          Some(cname) => named_content[cname] = c
          None => ()
        }
      _ => ()
    }
    content.push(obj)
  }

  {
    name,
    content,
    named_content,
    visits_should_be_counted,
    turn_index_should_be_counted,
    counting_at_start_only,
  }
}

///|
fn parse_runtime_object(json : Json) -> RuntimeObject raise InkError {
  match json {
    Array(arr) => Container(parse_container(arr, None))
    String(s) => parse_string_object(s)
    Number(n, repr~) =>
      match repr {
        Some(r) =>
          if r.contains(".") || r.contains("e") || r.contains("E") {
            Val(Float(n))
          } else {
            Val(Int(n.to_int()))
          }
        None => Val(Int(n.to_int()))
      }
    True => Val(Bool(true))
    False => Val(Bool(false))
    Object(obj) => parse_object_command(obj)
    Null => Void
  }
}

///|
fn parse_string_object(s : String) -> RuntimeObject {
  if s == "\n" {
    return Val(String("\n"))
  }
  if s.length() > 0 && s[0] == '^' {
    return Val(String(s[1:].to_owned()))
  }
  match s {
    "<>" => Glue
    "void" => Void
    "ev" => Control(EvalStart)
    "/ev" => Control(EvalEnd)
    "out" => Control(EvalOutput)
    "du" => Control(Duplicate)
    "pop" => Control(PopEvaluatedValue)
    "~ret" => Control(PopFunction)
    "->->" => Control(PopTunnel)
    "str" => Control(BeginString)
    "/str" => Control(EndString)
    "nop" => Control(NoOp)
    "choiceCnt" => Control(ChoiceCount)
    "turn" => Control(Turns)
    "turns" => Control(TurnsSince)
    "readc" => Control(ReadCount)
    "rnd" => Control(Random)
    "srnd" => Control(SeedRandom)
    "visit" => Control(VisitIndex)
    "seq" => Control(SequenceShuffleIndex)
    "thread" => Control(StartThread)
    "done" => Control(Done)
    "end" => Control(End)
    "#" => Control(BeginTag)
    "/#" => Control(EndTag)
    _ => NativeCall(s)
  }
}

///|
fn get_bool(obj : Map[String, Json], key : String) -> Bool {
  match obj.get(key) {
    Some(True) => true
    _ => false
  }
}

///|
fn parse_object_command(
  obj : Map[String, Json],
) -> RuntimeObject raise InkError {
  // Divert
  let mut target_str : String? = None
  let mut pushes_to_stack = false
  let mut stack_push_type = PushPopType::Tunnel
  let mut is_external = false

  match obj.get("->") {
    Some(String(p)) => target_str = Some(p)
    _ => ()
  }
  if target_str is None {
    match obj.get("->t->") {
      Some(String(p)) => {
        target_str = Some(p)
        pushes_to_stack = true
        stack_push_type = Tunnel
      }
      _ => ()
    }
  }
  if target_str is None {
    match obj.get("f()") {
      Some(String(p)) => {
        target_str = Some(p)
        pushes_to_stack = true
        stack_push_type = Function
      }
      _ => ()
    }
  }
  if target_str is None {
    match obj.get("x()") {
      Some(String(p)) => {
        target_str = Some(p)
        is_external = true
      }
      _ => ()
    }
  }

  match target_str {
    Some(t) => {
      let is_var = get_bool(obj, "var")
      let is_conditional = get_bool(obj, "c")
      let external_args = match obj.get("exArgs") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      let (target_path, variable_divert_name) = if is_var {
        (None, Some(t))
      } else {
        (Some(Path::from_string(t)), None)
      }
      return Divert({
        target_path,
        variable_divert_name,
        pushes_to_stack,
        stack_push_type,
        is_external,
        external_args,
        is_conditional,
      })
    }
    None => ()
  }

  // ChoicePoint
  match obj.get("*") {
    Some(String(p)) => {
      let flg = match obj.get("flg") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      return ChoicePoint({
        path_on_choice: Path::from_string(p),
        has_condition: (flg & 0x1) != 0,
        has_start_content: (flg & 0x2) != 0,
        has_choice_only_content: (flg & 0x4) != 0,
        is_invisible_default: (flg & 0x8) != 0,
        once_only: (flg & 0x10) != 0,
      })
    }
    _ => ()
  }

  // DivertTarget
  match obj.get("^->") {
    Some(String(p)) => return Val(DivertTarget(Path::from_string(p)))
    _ => ()
  }

  // VariablePointer
  match obj.get("^var") {
    Some(String(name)) => {
      let ci = match obj.get("ci") {
        Some(Number(n, ..)) => n.to_int()
        _ => 0
      }
      return Val(VariablePointer(name, ci))
    }
    _ => ()
  }

  // VarRef
  match obj.get("VAR?") {
    Some(String(name)) => return VarRef(name~, path_for_count=None)
    _ => ()
  }
  match obj.get("CNT?") {
    Some(String(p)) =>
      return VarRef(name="", path_for_count=Some(Path::from_string(p)))
    _ => ()
  }

  // VarAssign
  match obj.get("VAR=") {
    Some(String(name)) => {
      let re = get_bool(obj, "re")
      return VarAssign(name~, is_new_decl=!re, is_global=true)
    }
    _ => ()
  }
  match obj.get("temp=") {
    Some(String(name)) => {
      let re = get_bool(obj, "re")
      return VarAssign(name~, is_new_decl=!re, is_global=false)
    }
    _ => ()
  }

  // Tag
  match obj.get("#") {
    Some(String(tag)) => return Tag(tag)
    _ => ()
  }

  raise InvalidJson("Unknown command object in ink.json")
}
