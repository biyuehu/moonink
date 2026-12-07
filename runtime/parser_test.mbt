///|
test "path_from_string_and_to_string" {
  let abs = Path::from_string("knot.stitch.0")
  assert_eq(abs.is_relative, false)
  assert_eq(abs.components, [Name("knot"), Name("stitch"), Index(0)])
  assert_eq(abs.to_string(), "knot.stitch.0")

  let rel = Path::from_string(".^.1")
  assert_eq(rel.is_relative, true)
  assert_eq(rel.components, [Parent, Index(1)])
  assert_eq(rel.to_string(), ".^.1")

  let root = Path::from_string("")
  assert_eq(root, Path::root())
  assert_eq(root.to_string(), "")
}

///|
test "path_resolve_relative" {
  let base = Path::from_string("knot.stitch.2")
  let rel = Path::from_string(".^.1")
  let resolved = rel.resolve(base)
  assert_eq(resolved, Path::from_string("knot.stitch.1"))

  let rel2 = Path::from_string(".^.^.other.0")
  let resolved2 = rel2.resolve(base)
  assert_eq(resolved2, Path::from_string("knot.other.0"))
}

///|
test "parse_simple_ink_json" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    ["^Hello, world!", "\n", "done", {"#f": 5, "#n": "g-0"}],
    #|    "done",
    #|    {"#f": 1}
    #|  ]
    #|}
  let root = parse_ink_json(json)
  assert_eq(root.visits_should_be_counted, true)
  assert_eq(root.turn_index_should_be_counted, false)
  assert_eq(root.content.length(), 2)
  assert_eq(root.named_content.contains("g-0"), true)
  match root.named_content.get("g-0") {
    Some(g0) => {
      assert_eq(g0.visits_should_be_counted, true)
      assert_eq(g0.counting_at_start_only, true)
      assert_eq(g0.content[0], Val(String("Hello, world!")))
      assert_eq(g0.content[1], Val(String("\n")))
      assert_eq(g0.content[2], Control(Done))
    }
    None => fail("Expected g-0 container")
  }
}

///|
test "parse_divert_choice_and_vars" {
  let json =
    #|{
    #|  "inkVersion": 20,
    #|  "root": [
    #|    "ev",
    #|    {"VAR?": "x"},
    #|    1,
    #|    "+",
    #|    {"VAR=": "x", "re": true},
    #|    "/ev",
    #|    {"*": ".^.c-0", "flg": 20},
    #|    {"->": "knot_a", "c": true},
    #|    {"#": "my_tag"},
    #|    "<>",
    #|    "end",
    #|    null
    #|  ]
    #|}
  let root = parse_ink_json(json)
  assert_eq(root.content[0], Control(EvalStart))
  assert_eq(root.content[1], VarRef(name="x", path_for_count=None))
  assert_eq(root.content[2], Val(Int(1)))
  assert_eq(root.content[3], NativeCall("+"))
  assert_eq(
    root.content[4],
    VarAssign(name="x", is_new_decl=false, is_global=true),
  )
  assert_eq(root.content[5], Control(EvalEnd))
  match root.content[6] {
    ChoicePoint(cp) => {
      assert_eq(cp.has_choice_only_content, true)
      assert_eq(cp.once_only, true)
      assert_eq(cp.has_condition, false)
    }
    _ => fail("Expected ChoicePoint")
  }
  match root.content[7] {
    Divert(d) => {
      assert_eq(d.is_conditional, true)
      assert_eq(d.target_path, Some(Path::from_string("knot_a")))
    }
    _ => fail("Expected Divert")
  }
  assert_eq(root.content[8], Tag("my_tag"))
  assert_eq(root.content[9], Glue)
  assert_eq(root.content[10], Control(End))
}
