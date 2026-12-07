///|
test "eval_arithmetic_and_variables" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "ev", 10, {"VAR=": "x", "re": false}, "/ev",
    #|    "ev", {"VAR?": "x"}, 2, "*", 5, "+", "out", "/ev", "\n",
    #|    "done",
    #|    null
    #|  ]
    #|}
  let story = Story::from_json(json)
  let out = story.continue_maximally()
  assert_eq(out, "25\n")
}

///|
test "eval_string_begin_end" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "ev",
    #|    "str", "^Score: ", "ev", 42, "out", "/ev", "/str",
    #|    "out",
    #|    "/ev", "\n",
    #|    "done",
    #|    null
    #|  ]
    #|}
  let story = Story::from_json(json)
  let out = story.continue_maximally()
  assert_eq(out, "Score: 42\n")
}

///|
test "eval_function_and_tunnel" {
  let json =
    #|{
    #|  "inkVersion": 21,
    #|  "root": [
    #|    "ev", 3, {"f()": "double"}, "out", "/ev", "\n",
    #|    {"->t->": "my_tunnel"},
    #|    "^Back!", "\n",
    #|    "done",
    #|    {
    #|      "double": [
    #|        "ev", {"temp=": "n", "re": false}, "/ev",
    #|        "ev", {"VAR?": "n"}, 2, "*", "~ret", "/ev"
    #|      ],
    #|      "my_tunnel": [
    #|        "^In tunnel. ", "->->"
    #|      ]
    #|    }
    #|  ]
    #|}
  let story = Story::from_json(json)
  let out = story.continue_maximally()
  assert_eq(out, "6\nIn tunnel. Back!\n")
}
