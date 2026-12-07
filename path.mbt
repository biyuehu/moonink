///|
#derive(Eq, Debug)
pub(all) enum PathComponent {
  Index(Int32)
  Name(String)
  Parent
}

///|
#derive(Eq, Debug)
pub(all) struct Path {
  components : Array[PathComponent]
  is_relative : Bool
}

///|
#derive(Eq, Debug)
pub(all) struct Pointer {
  path : Path
  index : Int32
}

///|
pub fn Path::root() -> Path {
  { components: [], is_relative: false, }
}

///|
pub fn Pointer::null() -> Pointer {
  { path: Path::root(), index: -1, }
}

///|
pub fn Pointer::is_null(self : Pointer) -> Bool {
  self.index < 0
}

///|
fn parse_int_opt(s : String) -> Int32? {
  if s.length() == 0 {
    return None
  }
  let mut i = 0
  let mut neg = false
  if s[0] == '-' {
    neg = true
    i = 1
    if s.length() == 1 {
      return None
    }
  }
  let mut acc = 0
  while i < s.length() {
    let c = s[i]
    if c >= '0' && c <= '9' {
      acc = acc * 10 + (c.to_int() - '0'.to_int())
    } else {
      return None
    }
    i = i + 1
  }
  Some(if neg { -acc } else { acc })
}

///|
pub fn Path::from_string(s : String) -> Path {
  if s.length() == 0 {
    return Path::root()
  }
  let mut is_relative = false
  let mut rest = s
  if s[0] == '.' {
    is_relative = true
    rest = s[1:].to_owned()
  }
  let components : Array[PathComponent] = []
  if rest.length() > 0 {
    for part in rest.split(".") {
      let part_str = part.to_owned()
      if part_str.length() == 0 {
        continue
      }
      if part_str == "^" {
        components.push(Parent)
      } else {
        match parse_int_opt(part_str) {
          Some(idx) => components.push(Index(idx))
          None => components.push(Name(part_str))
        }
      }
    }
  }
  { components, is_relative, }
}

///|
pub fn Path::to_string(self : Path) -> String {
  let sb = StringBuilder::new()
  if self.is_relative {
    sb.write_char('.')
  }
  for i, comp in self.components {
    if i > 0 {
      sb.write_char('.')
    }
    match comp {
      Index(idx) => sb.write_string(idx.to_string())
      Name(name) => sb.write_string(name)
      Parent => sb.write_char('^')
    }
  }
  sb.to_string()
}

///|
/// 将相对路径基于当前容器路径解析为绝对路径。
pub fn Path::resolve(self : Path, base : Path) -> Path {
  if !self.is_relative {
    return self
  }
  let comps : Array[PathComponent] = []
  for c in base.components {
    comps.push(c)
  }
  for c in self.components {
    match c {
      Parent => if comps.length() > 0 { let _ = comps.pop() }
      _ => comps.push(c)
    }
  }
  { components: comps, is_relative: false, }
}

///|
/// 在当前路径末尾追加一个组件
pub fn Path::append(self : Path, comp : PathComponent) -> Path {
  let comps : Array[PathComponent] = []
  for c in self.components {
    comps.push(c)
  }
  comps.push(comp)
  { components: comps, is_relative: self.is_relative, }
}

///|
/// 根据绝对路径在根容器中查找目标容器与可选的指令下标。
/// 返回 (容器路径, 容器对象, 指令下标)。
pub fn Container::resolve_pointer(
  self : Container,
  abs_path : Path,
) -> (Path, Container, Int32)? {
  let mut cur_container = self
  let resolved_comps : Array[PathComponent] = []
  let len = abs_path.components.length()
  for i = 0; i < len; i = i + 1 {
    let comp = abs_path.components[i]
    match comp {
      Name(name) =>
        match cur_container.named_content.get(name) {
          Some(sub) => {
            cur_container = sub
            resolved_comps.push(Name(name))
          }
          None => return None
        }
      Index(idx) =>
        if idx >= 0 && idx < cur_container.content.length() {
          match cur_container.content[idx] {
            Container(sub) => {
              cur_container = sub
              resolved_comps.push(Index(idx))
            }
            _ =>
              // 如果最后一个组件是指令下标，则返回当前容器和该下标
              if i == len - 1 {
                return Some(
                  (
                    { components: resolved_comps, is_relative: false, },
                    cur_container,
                    idx,
                  ),
                )
              } else {
                return None
              }
          }
        } else {
          return None
        }
      Parent =>
        // 绝对路径中不应出现 Parent
        return None
    }
  }
  Some(({ components: resolved_comps, is_relative: false, }, cur_container, 0))
}
