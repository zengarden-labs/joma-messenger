//! Turtle! The hidden corner of the drawing tool (user, 2026-12-01): Logo's turtle with
//! Scratch's blocks. A program is a list of blocks; `repeat` and `if` hold blocks of
//! their own. Numbers can be expressions: `i` is the innermost repeat's turn (1, 2, …),
//! `j` and `k` the ones around it, `n` the grid's size, `x`, `y` and `heading` where
//! the turtle is; `+ - * / % ^`, `sin cos tan sqrt abs` (degrees), `rnd(a)`.
//! Conditions compare two of them: `i % 2 == 0`, `x < n/2 and y > 3`.
//!
//! The turtle starts in the middle, pen down, facing up; `right` turns clockwise.
//! Running a program gives the segments it draws, which the editor animates.

use serde::{Deserialize, Serialize};

#[derive(Clone, Debug, PartialEq, Serialize, Deserialize)]
#[serde(tag = "b", rename_all = "lowercase")]
pub enum Block {
    Forward { v: String },
    Back { v: String },
    Left { v: String },
    Right { v: String },
    #[serde(rename = "penup")]
    PenUp,
    #[serde(rename = "pendown")]
    PenDown,
    /// The pen's colour as a hue, 0-360 (an expression: `i * 10` makes rainbows).
    Hue { v: String },
    /// Back to the middle, facing up (the pen does not draw on the way).
    Home,
    /// Jump to x, y without drawing.
    Goto { x: String, y: String },
    Repeat { v: String, body: Vec<Block> },
    If { c: String, body: Vec<Block> },
}

impl Block {
    /// The block's name as the editor shows it.
    pub fn name(&self) -> &'static str {
        match self {
            Block::Forward { .. } => "forward",
            Block::Back { .. } => "back",
            Block::Left { .. } => "left",
            Block::Right { .. } => "right",
            Block::PenUp => "pen up",
            Block::PenDown => "pen down",
            Block::Hue { .. } => "colour",
            Block::Home => "home",
            Block::Goto { .. } => "go to",
            Block::Repeat { .. } => "repeat",
            Block::If { .. } => "if",
        }
    }

    /// A new block of a kind, with a value that draws something at once.
    pub fn new(kind: &str) -> Option<Block> {
        let v = |s: &str| s.to_owned();
        Some(match kind {
            "forward" => Block::Forward { v: v("10") },
            "back" => Block::Back { v: v("10") },
            "left" => Block::Left { v: v("90") },
            "right" => Block::Right { v: v("90") },
            "penup" => Block::PenUp,
            "pendown" => Block::PenDown,
            "hue" => Block::Hue { v: v("i * 30") },
            "home" => Block::Home,
            "goto" => Block::Goto { x: v("0"), y: v("0") },
            "repeat" => Block::Repeat { v: v("4"), body: Vec::new() },
            "if" => Block::If { c: v("i % 2 == 0"), body: Vec::new() },
            _ => return None,
        })
    }

    /// The editable values: (field name, text).
    pub fn fields(&self) -> Vec<(&'static str, String)> {
        match self {
            Block::Forward { v } | Block::Back { v } | Block::Left { v } | Block::Right { v } | Block::Hue { v } | Block::Repeat { v, .. } => vec![("v", v.clone())],
            Block::If { c, .. } => vec![("c", c.clone())],
            Block::Goto { x, y } => vec![("x", x.clone()), ("y", y.clone())],
            _ => Vec::new(),
        }
    }

    pub fn set_field(&mut self, field: &str, text: String) {
        match (self, field) {
            (Block::Forward { v } | Block::Back { v } | Block::Left { v } | Block::Right { v } | Block::Hue { v } | Block::Repeat { v, .. }, "v") => *v = text,
            (Block::If { c, .. }, "c") => *c = text,
            (Block::Goto { x, .. }, "x") => *x = text,
            (Block::Goto { y, .. }, "y") => *y = text,
            _ => {}
        }
    }

    pub fn body(&self) -> Option<&Vec<Block>> {
        match self {
            Block::Repeat { body, .. } | Block::If { body, .. } => Some(body),
            _ => None,
        }
    }

    pub fn body_mut(&mut self) -> Option<&mut Vec<Block>> {
        match self {
            Block::Repeat { body, .. } | Block::If { body, .. } => Some(body),
            _ => None,
        }
    }
}

/// A block by its path (indexes from the top level down through bodies).
pub fn at<'a>(prog: &'a [Block], path: &[usize]) -> Option<&'a Block> {
    let (first, rest) = path.split_first()?;
    let b = prog.get(*first)?;
    if rest.is_empty() { Some(b) } else { at(b.body()?, rest) }
}

/// Where the next block goes, given the chosen line (`end`: a repeat's or an if's end
/// line): inside a chosen repeat or if, else after the chosen block; at the end with none.
pub fn insert_point(prog: &[Block], sel: Option<&(Vec<usize>, bool)>) -> Vec<usize> {
    match sel {
        None => vec![prog.len()],
        Some((path, false)) if at(prog, path).is_some_and(|b| b.body().is_some()) => {
            let mut p = path.clone();
            p.push(0);
            p
        }
        Some((path, _)) => {
            let mut p = path.clone();
            if let Some(l) = p.last_mut() {
                *l += 1;
            }
            p
        }
    }
}

/// The repeat or if the next block goes into (the innermost), for "end repeat".
pub fn enclosing(prog: &[Block], sel: Option<&(Vec<usize>, bool)>) -> Option<Vec<usize>> {
    let mut p = insert_point(prog, sel);
    p.pop();
    (!p.is_empty()).then_some(p)
}

pub fn at_mut<'a>(prog: &'a mut [Block], path: &[usize]) -> Option<&'a mut Block> {
    let (first, rest) = path.split_first()?;
    let b = prog.get_mut(*first)?;
    if rest.is_empty() { Some(b) } else { at_mut(b.body_mut()?, rest) }
}

/// The list a path's block lives in, and its index there.
pub fn parent_mut<'a>(prog: &'a mut Vec<Block>, path: &[usize]) -> Option<(&'a mut Vec<Block>, usize)> {
    let (last, up) = path.split_last()?;
    if up.is_empty() {
        return Some((prog, *last));
    }
    Some((at_mut(prog, up)?.body_mut()?, *last))
}

/// Where the turtle is and what it is doing.
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Pose {
    pub x: f32,
    pub y: f32,
    /// Degrees, 0 = up, clockwise.
    pub heading: f32,
    pub pen: bool,
    pub color: u32,
}

/// One move: from, to, and the colour it drew in (none: the pen was up).
#[derive(Clone, Copy, Debug, PartialEq)]
pub struct Segment {
    pub from: (f32, f32),
    pub to: (f32, f32),
    pub color: Option<u32>,
    pub heading: f32,
}

/// What a run gives: the moves, and why it stopped early (an expression it could not
/// read, or too many moves).
#[derive(Debug, Default)]
pub struct Run {
    pub segments: Vec<Segment>,
    pub error: Option<String>,
}

/// More moves than this stop the run (a loop that never ends).
pub const MAX_MOVES: usize = 20_000;

pub fn run(prog: &[Block], size: usize, color: u32) -> Run {
    let mid = size as f32 / 2.;
    let mut st = State { pose: Pose { x: mid, y: mid, heading: 0., pen: true, color }, loops: Vec::new(), size: size as f32, out: Run::default(), seed: 0x2545_f491 };
    if let Err(e) = st.block_list(prog) {
        st.out.error = Some(e);
    }
    st.out
}

struct State {
    pose: Pose,
    loops: Vec<f64>,
    size: f32,
    out: Run,
    seed: u32,
}

impl State {
    fn eval(&mut self, src: &str) -> Result<f64, String> {
        let vars = Vars { loops: &self.loops, n: self.size as f64, x: (self.pose.x - self.size / 2.) as f64, y: (self.size / 2. - self.pose.y) as f64, heading: self.pose.heading as f64 };
        let mut p = Parser { s: src.as_bytes(), i: 0, vars, seed: &mut self.seed };
        let v = p.or()?;
        p.ws();
        if p.i < p.s.len() {
            return Err(format!("\"{src}\": did not understand \"{}\"", &src[p.i..]));
        }
        if !v.is_finite() {
            return Err(format!("\"{src}\" is not a number here"));
        }
        Ok(v)
    }

    fn block_list(&mut self, list: &[Block]) -> Result<(), String> {
        for b in list {
            if self.out.segments.len() >= MAX_MOVES {
                return Err(format!("stopped after {MAX_MOVES} moves"));
            }
            self.block(b)?;
        }
        Ok(())
    }

    fn walk(&mut self, d: f32) {
        let r = self.pose.heading.to_radians();
        let from = (self.pose.x, self.pose.y);
        // Snapped to 1/1000 of a cell: sin(90°) is not quite 1, and 23.9999 would land
        // one cell short.
        let snap = |v: f32| (v * 1000.).round() / 1000.;
        self.pose.x = snap(self.pose.x + d * r.sin());
        self.pose.y = snap(self.pose.y - d * r.cos());
        self.out.segments.push(Segment { from, to: (self.pose.x, self.pose.y), color: self.pose.pen.then_some(self.pose.color), heading: self.pose.heading });
    }

    fn turn(&mut self, a: f32) {
        self.pose.heading = (self.pose.heading + a).rem_euclid(360.);
        // A turn shows as a move of length 0, so the animation shows the turtle turning.
        let p = (self.pose.x, self.pose.y);
        self.out.segments.push(Segment { from: p, to: p, color: None, heading: self.pose.heading });
    }

    fn jump(&mut self, x: f32, y: f32) {
        let from = (self.pose.x, self.pose.y);
        self.pose.x = x;
        self.pose.y = y;
        self.out.segments.push(Segment { from, to: (x, y), color: None, heading: self.pose.heading });
    }

    fn block(&mut self, b: &Block) -> Result<(), String> {
        match b {
            Block::Forward { v } => {
                let d = self.eval(v)? as f32;
                self.walk(d)
            }
            Block::Back { v } => {
                let d = self.eval(v)? as f32;
                self.walk(-d)
            }
            Block::Left { v } => {
                let a = self.eval(v)? as f32;
                self.turn(-a)
            }
            Block::Right { v } => {
                let a = self.eval(v)? as f32;
                self.turn(a)
            }
            Block::PenUp => self.pose.pen = false,
            Block::PenDown => self.pose.pen = true,
            Block::Hue { v } => {
                let h = self.eval(v)?.rem_euclid(360.) as f32;
                self.pose.color = crate::avatar::hsl(h / 360., 0.85, 0.6);
            }
            Block::Home => {
                let mid = self.size / 2.;
                self.jump(mid, mid);
                self.pose.heading = 0.;
            }
            Block::Goto { x, y } => {
                let (x, y) = (self.eval(x)? as f32, self.eval(y)? as f32);
                let mid = self.size / 2.;
                self.jump(mid + x, mid - y);
            }
            Block::Repeat { v, body } => {
                let times = self.eval(v)?.round().max(0.) as u64;
                for i in 1..=times {
                    self.loops.push(i as f64);
                    let r = self.block_list(body);
                    self.loops.pop();
                    r?;
                }
            }
            Block::If { c, body } => {
                if self.eval(c)? != 0. {
                    self.block_list(body)?;
                }
            }
        }
        Ok(())
    }
}

struct Vars<'a> {
    loops: &'a [f64],
    n: f64,
    x: f64,
    y: f64,
    heading: f64,
}

/// Expressions: or > and > comparison > + - > * / % > ^ > unary > atoms.
struct Parser<'a> {
    s: &'a [u8],
    i: usize,
    vars: Vars<'a>,
    seed: &'a mut u32,
}

impl Parser<'_> {
    fn ws(&mut self) {
        while self.i < self.s.len() && self.s[self.i].is_ascii_whitespace() {
            self.i += 1;
        }
    }

    fn eat(&mut self, t: &str) -> bool {
        self.ws();
        if self.s[self.i..].starts_with(t.as_bytes()) {
            // A word must end there ("and" is not the start of "android").
            let word = t.bytes().all(|c| c.is_ascii_alphabetic());
            if word && self.s.get(self.i + t.len()).is_some_and(|c| c.is_ascii_alphanumeric()) {
                return false;
            }
            self.i += t.len();
            true
        } else {
            false
        }
    }

    fn or(&mut self) -> Result<f64, String> {
        let mut v = self.and()?;
        while self.eat("or") {
            let r = self.and()?;
            v = ((v != 0.) || (r != 0.)) as u8 as f64;
        }
        Ok(v)
    }

    fn and(&mut self) -> Result<f64, String> {
        let mut v = self.cmp()?;
        while self.eat("and") {
            let r = self.cmp()?;
            v = ((v != 0.) && (r != 0.)) as u8 as f64;
        }
        Ok(v)
    }

    fn cmp(&mut self) -> Result<f64, String> {
        let l = self.sum()?;
        for op in ["==", "!=", "<=", ">=", "<", ">", "="] {
            if self.eat(op) {
                let r = self.sum()?;
                let t = match op {
                    "==" | "=" => (l - r).abs() < 1e-9,
                    "!=" => (l - r).abs() >= 1e-9,
                    "<=" => l <= r,
                    ">=" => l >= r,
                    "<" => l < r,
                    _ => l > r,
                };
                return Ok(t as u8 as f64);
            }
        }
        Ok(l)
    }

    fn sum(&mut self) -> Result<f64, String> {
        let mut v = self.product()?;
        loop {
            if self.eat("+") {
                v += self.product()?;
            } else if self.eat("-") {
                v -= self.product()?;
            } else {
                return Ok(v);
            }
        }
    }

    fn product(&mut self) -> Result<f64, String> {
        let mut v = self.power()?;
        loop {
            if self.eat("*") {
                v *= self.power()?;
            } else if self.eat("/") {
                v /= self.power()?;
            } else if self.eat("%") {
                v = v.rem_euclid(self.power()?);
            } else {
                return Ok(v);
            }
        }
    }

    fn power(&mut self) -> Result<f64, String> {
        let b = self.unary()?;
        if self.eat("^") { Ok(b.powf(self.power()?)) } else { Ok(b) }
    }

    fn unary(&mut self) -> Result<f64, String> {
        if self.eat("-") {
            return Ok(-self.unary()?);
        }
        if self.eat("not") {
            return Ok((self.unary()? == 0.) as u8 as f64);
        }
        self.atom()
    }

    fn atom(&mut self) -> Result<f64, String> {
        self.ws();
        if self.eat("(") {
            let v = self.or()?;
            if !self.eat(")") {
                return Err("a ( without its )".into());
            }
            return Ok(v);
        }
        let start = self.i;
        while self.i < self.s.len() && (self.s[self.i].is_ascii_digit() || self.s[self.i] == b'.') {
            self.i += 1;
        }
        if self.i > start {
            let t = std::str::from_utf8(&self.s[start..self.i]).unwrap_or("");
            return t.parse().map_err(|_| format!("\"{t}\" is not a number"));
        }
        while self.i < self.s.len() && (self.s[self.i].is_ascii_alphabetic() || self.s[self.i] == b'_') {
            self.i += 1;
        }
        let word = std::str::from_utf8(&self.s[start..self.i]).unwrap_or("").to_owned();
        let loop_var = |k: usize| self.vars.loops.iter().rev().nth(k).copied().unwrap_or(0.);
        let v = match word.as_str() {
            "i" => loop_var(0),
            "j" => loop_var(1),
            "k" => loop_var(2),
            "n" => self.vars.n,
            "x" => self.vars.x,
            "y" => self.vars.y,
            "heading" => self.vars.heading,
            "pi" => std::f64::consts::PI,
            "sin" | "cos" | "tan" | "sqrt" | "abs" | "rnd" | "round" => {
                if !self.eat("(") {
                    return Err(format!("{word} needs ( )"));
                }
                let a = self.or()?;
                if !self.eat(")") {
                    return Err(format!("{word}( without its )"));
                }
                match word.as_str() {
                    "sin" => a.to_radians().sin(),
                    "cos" => a.to_radians().cos(),
                    "tan" => a.to_radians().tan(),
                    "sqrt" => a.sqrt(),
                    "abs" => a.abs(),
                    "round" => a.round(),
                    _ => {
                        // xorshift: the same drawing every run.
                        let mut s = *self.seed;
                        s ^= s << 13;
                        s ^= s >> 17;
                        s ^= s << 5;
                        *self.seed = s;
                        (s as f64 / u32::MAX as f64) * a
                    }
                }
            }
            "" => return Err(format!("expected a number at \"{}\"", std::str::from_utf8(&self.s[self.i..]).unwrap_or(""))),
            w => return Err(format!("unknown word \"{w}\" (i, j, k, n, x, y, heading, sin, cos…)")),
        };
        Ok(v)
    }
}

/// Programs to start from: name, what it shows, the grid size it looks best at, blocks.
pub fn examples() -> Vec<(&'static str, &'static str, usize, Vec<Block>)> {
    let f = |v: &str| Block::Forward { v: v.into() };
    let r = |v: &str| Block::Right { v: v.into() };
    let l = |v: &str| Block::Left { v: v.into() };
    let hue = |v: &str| Block::Hue { v: v.into() };
    let rep = |v: &str, body: Vec<Block>| Block::Repeat { v: v.into(), body };
    let iff = |c: &str, body: Vec<Block>| Block::If { c: c.into(), body };
    let go = |x: &str, y: &str| Block::Goto { x: x.into(), y: y.into() };
    vec![
        ("square", "four sides, four turns", 32, vec![go("-8", "-8"), rep("4", vec![f("16"), r("90")])]),
        ("circle", "36 small steps, 10° each", 48, vec![go("-14", "0"), rep("36", vec![f("2.5"), r("10")])]),
        ("star", "five lines, 144° apart", 48, vec![hue("50"), go("-15", "-5"), r("90"), rep("5", vec![f("30"), r("144")])]),
        ("flower", "twelve circles turned around the middle", 96, vec![rep("12", vec![hue("i * 30"), rep("36", vec![f("2.6"), r("10")]), r("30")])]),
        ("square spiral", "each side one longer: forward i", 64, vec![rep("60", vec![hue("i * 6"), f("i"), r("90")])]),
        ("swirl", "turn 89° instead of 90°", 96, vec![rep("150", vec![hue("i * 2.4"), f("i / 2.2"), r("89")])]),
        ("golden sunflower", "each seed 137.5° from the last, further out", 128, vec![
            Block::PenUp,
            rep("300", vec![hue("i * 1.2"), Block::Home, r("i * 137.508"), f("2.9 * sqrt(i)"), Block::PenDown, f("0.5"), Block::PenUp]),
        ]),
        ("staircase", "if picks every other turn", 64, vec![go("-24", "-24"), rep("12", vec![f("4"), iff("i % 2 == 1", vec![r("90")]), iff("i % 2 == 0", vec![l("90")])])]),
        ("snowflake", "six branches, each with two twigs", 96, vec![
            hue("200"),
            rep("6", vec![f("16"), rep("2", vec![l("45"), f("6"), Block::Back { v: "6".into() }, r("90"), f("6"), Block::Back { v: "6".into() }, l("45"), f("6")]), Block::Back { v: "28".into() }, r("60")]),
        ]),
        ("rainbow rose", "a polygon turned 36 times, a new colour each time", 128, vec![rep("36", vec![hue("i * 10"), rep("5", vec![f("22"), r("72")]), r("10")])]),
    ]
}

#[cfg(test)]
mod tests {
    #[test]
    fn end_repeat_steps_out() {
        use super::*;
        let mut rep = Block::new("repeat").unwrap();
        if let Block::Repeat { body, .. } = &mut rep {
            let mut inner = Block::new("repeat").unwrap();
            if let Block::Repeat { body, .. } = &mut inner {
                body.push(Block::new("forward").unwrap());
            }
            body.push(inner);
        }
        let prog = vec![Block::new("penup").unwrap(), rep];
        // Nothing chosen, or a plain block at the top: not inside anything.
        assert_eq!(enclosing(&prog, None), None);
        assert_eq!(enclosing(&prog, Some(&(vec![0], false))), None);
        // The forward inside two repeats: the inner one; its end line: the outer one;
        // the outer one's end line: nothing.
        assert_eq!(enclosing(&prog, Some(&(vec![1, 0, 0], false))), Some(vec![1, 0]));
        assert_eq!(enclosing(&prog, Some(&(vec![1, 0], true))), Some(vec![1]));
        assert_eq!(enclosing(&prog, Some(&(vec![1], true))), None);
        // A chosen repeat: blocks go inside it.
        assert_eq!(insert_point(&prog, Some(&(vec![1], false))), vec![1, 0]);
        assert_eq!(enclosing(&prog, Some(&(vec![1], false))), Some(vec![1]));
    }

    use super::*;

    #[test]
    fn square_closes() {
        let (_, _, size, prog) = examples().into_iter().find(|e| e.0 == "square").unwrap();
        let r = run(&prog, size, 0xffffff);
        assert!(r.error.is_none());
        let last = r.segments.iter().rev().find(|s| s.from != s.to).unwrap();
        // Back where the square started (the go to).
        assert!((last.to.0 - 8.).abs() < 1e-3 && (last.to.1 - 24.).abs() < 1e-3, "{last:?}");
    }

    #[test]
    fn expressions() {
        let prog = vec![Block::Repeat { v: "3".into(), body: vec![Block::Forward { v: "i * 2 + 1".into() }] }];
        let r = run(&prog, 32, 0);
        let lens: Vec<f32> = r.segments.iter().map(|s| (s.from.1 - s.to.1)).collect();
        assert_eq!(lens, vec![3., 5., 7.]);
        let bad = run(&[Block::Forward { v: "2 +".into() }], 32, 0);
        assert!(bad.error.is_some());
        let unknown = run(&[Block::Forward { v: "zz".into() }], 32, 0);
        assert!(unknown.error.unwrap().contains("zz"));
    }

    #[test]
    fn conditions_and_words() {
        let prog = vec![Block::Repeat { v: "4".into(), body: vec![Block::If { c: "i % 2 == 0 and not (i == 4)".into(), body: vec![Block::Forward { v: "1".into() }] }] }];
        assert_eq!(run(&prog, 16, 0).segments.len(), 1);
    }

    #[test]
    fn endless_loops_stop() {
        let prog = vec![Block::Repeat { v: "100000000".into(), body: vec![Block::Forward { v: "1".into() }] }];
        let r = run(&prog, 16, 0);
        assert!(r.error.is_some() && r.segments.len() <= MAX_MOVES + 1);
    }

    #[test]
    fn every_example_runs() {
        for (name, _, size, prog) in examples() {
            let r = run(&prog, size, 0xffffff);
            assert!(r.error.is_none(), "{name}: {:?}", r.error);
            assert!(r.segments.iter().any(|s| s.color.is_some()), "{name} draws nothing");
        }
    }

    #[test]
    fn programs_round_trip_as_json() {
        for (_, _, _, prog) in examples() {
            let s = serde_json::to_string(&prog).unwrap();
            assert_eq!(serde_json::from_str::<Vec<Block>>(&s).unwrap(), prog);
        }
    }

    #[test]
    fn paths() {
        let mut prog = vec![Block::PenUp, Block::Repeat { v: "2".into(), body: vec![Block::Home, Block::PenDown] }];
        assert_eq!(at(&prog, &[1, 1]), Some(&Block::PenDown));
        let (list, i) = parent_mut(&mut prog, &[1, 0]).unwrap();
        list.remove(i);
        assert_eq!(at(&prog, &[1, 0]), Some(&Block::PenDown));
    }
}
