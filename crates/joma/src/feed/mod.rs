//! The feed: channels run by @joma (discussion 2026-12-03-feed, docs/design/08-feed.md).
//!
//! A channel is a Jami conversation that the @joma agent account started, with its owner
//! as a member. @joma posts cards in it; the owner (and whoever they invite) reacts and
//! comments. What a channel looks for is its [`Recipe`]: kept here on the machine that
//! runs it, and posted into the channel when it changes so its followers can read it.
//!
//! This module has no UI and no daemon: the card format, recipes, the store on disk and
//! the usage log. `sources` collects items without a model, `llm` runs the model roles,
//! `run` is one channel run, `agent` is @joma itself.

pub mod agent;
pub mod llm;
pub mod run;
pub mod sources;

use std::collections::BTreeMap;
use std::path::PathBuf;

use serde::{Deserialize, Serialize};

/// The last line of a card message starts with this, then the card as JSON. The lines
/// above are the card in words, which is what a Jami app without Joma shows.
pub const MARK: &str = "⟦joma⟧";

/// What a card is.
#[derive(Debug, Clone, Copy, Default, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Kind {
    /// One thing found: a link with its summary.
    #[default]
    Post,
    /// Several sources on one topic, told as one story.
    Story,
    /// A channel @joma proposes (in its chat), with the recipe.
    Draft,
    /// The channel's recipe (posted when it is made or changed).
    Recipe,
    /// A change to the recipe, with what was added and removed.
    Change,
}

/// Where something comes from: `hn`, `reddit`, `youtube`, `rss`, `github`, `web`,
/// `wikipedia`, and its name (`r/hyprland`, a blog's title, a YouTube channel).
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Source {
    pub kind: String,
    #[serde(default)]
    pub name: String,
}

#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Link {
    pub title: String,
    pub url: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub kind: String,
}

/// A card: a post, a story, a draft, a recipe or a change.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct Card {
    #[serde(rename = "t", default)]
    pub kind: Kind,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub title: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub url: String,
    #[serde(default)]
    pub source: Source,
    /// A picture for the card (a URL): the video's thumbnail, the page's og:image.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub image: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub summary: String,
    /// Why @joma proposes it, from the reader's side.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub why: String,
    /// Points, comments, length: what the source says about it.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub meta: String,
    /// A story's sources, or links related to a post.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub links: Vec<Link>,
    /// Terms in the card a reader may not know, with their Wikipedia page.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub wiki: Vec<Link>,
    /// Found because someone asked @joma in a comment.
    #[serde(default, skip_serializing_if = "is_false")]
    pub asked: bool,
    /// The channel's name.
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub channel: String,
    /// A draft's or a recipe card's recipe.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub recipe: Option<Recipe>,
    /// A change: what the recipe gained and lost.
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub plus: Vec<String>,
    #[serde(default, skip_serializing_if = "Vec::is_empty")]
    pub minus: Vec<String>,
}

fn is_false(b: &bool) -> bool {
    !*b
}

impl Card {
    /// The message that carries the card: words first, the JSON on the last line.
    pub fn encode(&self) -> String {
        let mut words = String::new();
        let head = match self.kind {
            Kind::Post | Kind::Story => "🗞",
            Kind::Draft => "📝 draft:",
            Kind::Recipe => "📜 recipe:",
            Kind::Change => "♻ recipe changed:",
        };
        words.push_str(head);
        words.push(' ');
        words.push_str(if self.title.is_empty() { &self.channel } else { &self.title });
        words.push('\n');
        if !self.summary.is_empty() {
            words.push_str(&self.summary);
            words.push('\n');
        }
        for p in &self.plus {
            words.push_str(&format!("+ {p}\n"));
        }
        for m in &self.minus {
            words.push_str(&format!("− {m}\n"));
        }
        if !self.url.is_empty() {
            words.push_str(&self.url);
            words.push('\n');
        }
        for l in &self.links {
            words.push_str(&format!("· {} {}\n", l.title, l.url));
        }
        let json = serde_json::to_string(self).unwrap_or_default();
        format!("{words}{MARK}{json}")
    }

    /// The card in a message, if it carries one.
    pub fn decode(text: &str) -> Option<Card> {
        let line = text.lines().rev().find(|l| l.starts_with(MARK))?;
        serde_json::from_str(&line[MARK.len()..]).ok()
    }

    /// The text before the card's JSON (what other apps show).
    pub fn words(text: &str) -> &str {
        match text.rfind(MARK) {
            Some(i) => text[..i].trim_end(),
            None => text,
        }
    }
}

/// Is this message a card?
pub fn is_card(text: &str) -> bool {
    text.contains(MARK) && Card::decode(text).is_some()
}

/// Where a channel looks: `hn` (a search, or the front page when empty), `reddit`
/// (`r/name`, or `search:words`), `youtube` (a channel: `UC…` id or `@handle`), `rss`
/// (a feed's URL: blogs, news sites), `github` (`owner/repo`: its releases), `web` (a
/// search the scout model runs).
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct SourceSpec {
    pub kind: String,
    pub target: String,
    #[serde(default, skip_serializing_if = "String::is_empty")]
    pub label: String,
}

/// A line @joma learned from reactions and comments: more of (`plus`) or less of.
#[derive(Debug, Clone, Default, PartialEq, Eq, Serialize, Deserialize)]
pub struct Learned {
    pub text: String,
    pub plus: bool,
    /// When (unix seconds) and why: `3 👍`, `comment`.
    #[serde(default)]
    pub at: i64,
    #[serde(default)]
    pub cause: String,
}

/// Which model does which part of the work (user, 2026-12-03: cheap models for the
/// bulk, a better one where it shows). Model names as Claude Code takes them: `haiku`,
/// `sonnet`, `opus`, or a full id.
#[derive(Debug, Clone, PartialEq, Eq, Serialize, Deserialize)]
pub struct Roles {
    /// Scores what the sources found against the recipe; runs web searches.
    #[serde(default = "haiku")]
    pub scout: String,
    /// Reads what passed and writes the cards, stories included.
    #[serde(default = "sonnet")]
    pub writer: String,
    /// Talks: the @joma chat, answers in comments, recipe changes.
    #[serde(default = "sonnet")]
    pub chat: String,
}

fn haiku() -> String {
    "haiku".into()
}
fn sonnet() -> String {
    "sonnet".into()
}

impl Default for Roles {
    fn default() -> Self {
        Roles { scout: haiku(), writer: sonnet(), chat: sonnet() }
    }
}

impl Roles {
    pub fn get(&self, role: Role) -> &str {
        match role {
            Role::Scout => &self.scout,
            Role::Writer => &self.writer,
            Role::Chat => &self.chat,
        }
    }

    pub fn set(&mut self, role: Role, model: &str) {
        match role {
            Role::Scout => self.scout = model.into(),
            Role::Writer => self.writer = model.into(),
            Role::Chat => self.chat = model.into(),
        }
    }
}

#[derive(Debug, Clone, Copy, PartialEq, Eq, Serialize, Deserialize)]
#[serde(rename_all = "lowercase")]
pub enum Role {
    Scout,
    Writer,
    Chat,
}

impl Role {
    pub const ALL: [Role; 3] = [Role::Scout, Role::Writer, Role::Chat];

    pub fn name(self) -> &'static str {
        match self {
            Role::Scout => "scout",
            Role::Writer => "writer",
            Role::Chat => "chat",
        }
    }

    pub fn what(self) -> &'static str {
        match self {
            Role::Scout => "scores what the sources found, runs web searches",
            Role::Writer => "reads what passed and writes the cards and stories",
            Role::Chat => "talks with you, answers @joma in comments, edits recipes",
        }
    }
}

/// The models Settings offers for a role.
pub const MODELS: [&str; 3] = ["haiku", "sonnet", "opus"];

/// A channel's algorithm (discussion question 6): the prompt, then the structured part.
#[derive(Debug, Clone, PartialEq, Serialize, Deserialize)]
pub struct Recipe {
    pub name: String,
    /// What the channel is about, in the owner's words.
    #[serde(default)]
    pub prompt: String,
    #[serde(default)]
    pub looks_for: Vec<String>,
    #[serde(default)]
    pub skips: Vec<String>,
    #[serde(default)]
    pub sources: Vec<SourceSpec>,
    #[serde(default)]
    pub learned: Vec<Learned>,
    /// Local times (`HH:MM`) of the runs.
    #[serde(default = "default_times")]
    pub times: Vec<String>,
    #[serde(default = "six")]
    pub max_posts: u32,
    /// Old posts are welcome too (a blog's archive), not only new ones.
    #[serde(default)]
    pub include_old: bool,
    /// Models for this channel; empty fields take the global ones.
    #[serde(default, skip_serializing_if = "Option::is_none")]
    pub roles: Option<Roles>,
    /// Who may call @joma in its comments: `me` or `members`.
    #[serde(default = "me")]
    pub callers: String,
}

fn default_times() -> Vec<String> {
    vec!["08:00".into(), "14:00".into(), "20:00".into()]
}
fn six() -> u32 {
    6
}
fn me() -> String {
    "me".into()
}

impl Default for Recipe {
    fn default() -> Self {
        Recipe {
            name: String::new(),
            prompt: String::new(),
            looks_for: vec![],
            skips: vec![],
            sources: vec![],
            learned: vec![],
            times: default_times(),
            max_posts: six(),
            include_old: false,
            roles: None,
            callers: me(),
        }
    }
}

impl Recipe {
    /// The recipe as the models read it.
    pub fn brief(&self) -> String {
        let mut s = format!("Channel: {}\n", self.name);
        if !self.prompt.is_empty() {
            s += &format!("About: {}\n", self.prompt);
        }
        if !self.looks_for.is_empty() {
            s += &format!("Looks for: {}\n", self.looks_for.join("; "));
        }
        if !self.skips.is_empty() {
            s += &format!("Skips: {}\n", self.skips.join("; "));
        }
        let more: Vec<&str> = self.learned.iter().filter(|l| l.plus).map(|l| l.text.as_str()).collect();
        let less: Vec<&str> = self.learned.iter().filter(|l| !l.plus).map(|l| l.text.as_str()).collect();
        if !more.is_empty() {
            s += &format!("Learned, more of: {}\n", more.join("; "));
        }
        if !less.is_empty() {
            s += &format!("Learned, less of: {}\n", less.join("; "));
        }
        if self.include_old {
            s += "Older posts are welcome too, not only new ones.\n";
        }
        s
    }

    /// Lines of the recipe as one list, to compare two versions.
    fn lines(&self) -> Vec<String> {
        let mut v: Vec<String> = vec![];
        v.extend(self.looks_for.iter().map(|l| format!("looks for: {l}")));
        v.extend(self.skips.iter().map(|l| format!("skips: {l}")));
        v.extend(self.sources.iter().map(|s| format!("source: {} {}", s.kind, s.target)));
        v.extend(self.learned.iter().map(|l| format!("learned: {} {}", if l.plus { "more of" } else { "less of" }, l.text)));
        v.push(format!("runs at {}", self.times.join(", ")));
        v.push(format!("at most {} posts a run", self.max_posts));
        if !self.prompt.is_empty() {
            v.push(format!("about: {}", self.prompt));
        }
        v
    }

    /// What `new` added and removed compared with this one.
    pub fn diff(&self, new: &Recipe) -> (Vec<String>, Vec<String>) {
        let (a, b) = (self.lines(), new.lines());
        let plus = b.iter().filter(|l| !a.contains(l)).cloned().collect();
        let minus = a.iter().filter(|l| !b.contains(l)).cloned().collect();
        (plus, minus)
    }

    /// The next run after `now` (local `HH:MM` minutes of the day, and the day's
    /// minute now): minutes to wait.
    pub fn minutes_to_next(&self, now_min: u32) -> Option<u32> {
        let mut best = None;
        for t in &self.times {
            let Some((h, m)) = t.split_once(':') else { continue };
            let (Ok(h), Ok(m)) = (h.trim().parse::<u32>(), m.trim().parse::<u32>()) else { continue };
            let at = h * 60 + m;
            let wait = if at > now_min { at - now_min } else { at + 1440 - now_min };
            best = Some(best.map_or(wait, |b: u32| b.min(wait)));
        }
        best
    }
}

/// One channel as this machine runs it.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct Channel {
    /// The conversation.
    pub id: String,
    pub recipe: Recipe,
    /// Off: no runs, and the feed hides it.
    #[serde(default = "yes")]
    pub on: bool,
    /// Earlier recipes, newest last, for undo.
    #[serde(default)]
    pub history: Vec<Recipe>,
    /// Unix seconds of the last run.
    #[serde(default)]
    pub last_run: i64,
}

fn yes() -> bool {
    true
}

/// A reaction or comment on one of the channel's cards, for learning.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct Feedback {
    pub title: String,
    pub emoji: String,
    pub at: i64,
}

/// What @joma keeps for an account, in `$XDG_CONFIG_HOME/joma/feed/<account>.json`.
#[derive(Debug, Clone, Default, Serialize, Deserialize)]
pub struct State {
    /// The account @joma runs as (its own, on this machine).
    #[serde(default)]
    pub agent: String,
    /// Its URI.
    #[serde(default)]
    pub agent_uri: String,
    /// The owner's URI.
    #[serde(default)]
    pub owner_uri: String,
    /// The @joma chat: the conversation between the owner and the agent.
    #[serde(default)]
    pub chat: String,
    #[serde(default)]
    pub channels: Vec<Channel>,
    /// Models by role.
    #[serde(default)]
    pub roles: Roles,
    /// URLs already shown or judged, by channel.
    #[serde(default)]
    pub seen: BTreeMap<String, Vec<String>>,
    /// Reactions to learn from, by channel; cleared once learned.
    #[serde(default)]
    pub feedback: BTreeMap<String, Vec<Feedback>>,
    /// The latest draft proposed in the chat, by its message id.
    #[serde(default)]
    pub drafts: BTreeMap<String, Recipe>,
}

impl State {
    pub fn channel(&self, id: &str) -> Option<&Channel> {
        self.channels.iter().find(|c| c.id == id)
    }

    pub fn channel_mut(&mut self, id: &str) -> Option<&mut Channel> {
        self.channels.iter_mut().find(|c| c.id == id)
    }

    /// A channel by name (any case) or id.
    pub fn find(&self, name: &str) -> Option<&Channel> {
        let n = name.trim().to_lowercase();
        self.channels.iter().find(|c| c.id == name || c.recipe.name.to_lowercase() == n)
    }

    /// The models for a channel: its own, else the global ones.
    pub fn roles_for(&self, id: &str) -> Roles {
        self.channel(id).and_then(|c| c.recipe.roles.clone()).unwrap_or_else(|| self.roles.clone())
    }

    /// Remember URLs as seen for a channel (the newest 2000).
    pub fn mark_seen(&mut self, channel: &str, urls: impl IntoIterator<Item = String>) {
        let v = self.seen.entry(channel.to_owned()).or_default();
        for u in urls {
            if !v.contains(&u) {
                v.push(u);
            }
        }
        let n = v.len();
        if n > 2000 {
            v.drain(..n - 2000);
        }
    }

    pub fn is_seen(&self, channel: &str, url: &str) -> bool {
        self.seen.get(channel).is_some_and(|v| v.iter().any(|u| u == url))
    }
}

fn xdg(var: &str, fallback: &str) -> PathBuf {
    std::env::var_os(var)
        .map(PathBuf::from)
        .or_else(|| std::env::var_os("HOME").map(|h| PathBuf::from(h).join(fallback)))
        .unwrap_or_else(|| PathBuf::from("."))
}

pub fn dir() -> PathBuf {
    xdg("XDG_CONFIG_HOME", ".config").join("joma/feed")
}

/// Pictures of cards, downloaded once.
pub fn image_dir() -> PathBuf {
    xdg("XDG_CACHE_HOME", ".cache").join("joma/feed")
}

fn state_path(account: &str) -> PathBuf {
    dir().join(format!("{account}.json"))
}

impl State {
    pub fn load(account: &str) -> State {
        std::fs::read_to_string(state_path(account)).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default()
    }

    pub fn save(&self, account: &str) -> anyhow::Result<()> {
        std::fs::create_dir_all(dir())?;
        let path = state_path(account);
        let tmp = path.with_extension("json.tmp");
        std::fs::write(&tmp, serde_json::to_string_pretty(self)?)?;
        std::fs::rename(tmp, path)?;
        Ok(())
    }
}

/// The agent accounts of this machine (their ids), from every owner's state.
pub fn agent_accounts() -> Vec<String> {
    let Ok(rd) = std::fs::read_dir(dir()) else { return vec![] };
    rd.flatten()
        .filter(|e| e.path().extension().is_some_and(|x| x == "json"))
        .filter_map(|e| serde_json::from_str::<State>(&std::fs::read_to_string(e.path()).ok()?).ok())
        .map(|s| s.agent)
        .filter(|a| !a.is_empty())
        .collect()
}

/// The accounts a person uses here: the daemon's, without @joma's.
pub fn user_accounts() -> Vec<String> {
    let agents = agent_accounts();
    joma_jami::accounts().unwrap_or_default().into_iter().filter(|a| !agents.contains(a)).collect()
}

/// One model call, as the usage log keeps it.
#[derive(Debug, Clone, Default, PartialEq, Serialize, Deserialize)]
pub struct Usage {
    pub at: i64,
    /// The channel's conversation, or `chat`.
    pub channel: String,
    pub role: String,
    pub model: String,
    pub input: u64,
    pub output: u64,
    /// What it would cost at list prices (on a subscription it counts against its
    /// limits instead).
    pub cost: f64,
}

fn usage_path(account: &str) -> PathBuf {
    xdg("XDG_DATA_HOME", ".local/share").join("joma/feed").join(format!("{account}-usage.jsonl"))
}

pub fn log_usage(account: &str, u: &Usage) {
    let path = usage_path(account);
    if let Some(d) = path.parent() {
        let _ = std::fs::create_dir_all(d);
    }
    use std::io::Write;
    if let Ok(mut f) = std::fs::OpenOptions::new().create(true).append(true).open(path) {
        let _ = writeln!(f, "{}", serde_json::to_string(u).unwrap_or_default());
    }
}

/// Model calls since `since` (unix seconds).
pub fn usage_since(account: &str, since: i64) -> Vec<Usage> {
    std::fs::read_to_string(usage_path(account))
        .unwrap_or_default()
        .lines()
        .filter_map(|l| serde_json::from_str::<Usage>(l).ok())
        .filter(|u| u.at >= since)
        .collect()
}

/// Totals: calls, tokens in and out, cost.
pub fn totals<'a>(v: impl IntoIterator<Item = &'a Usage>) -> (usize, u64, u64, f64) {
    v.into_iter().fold((0, 0, 0, 0.), |(n, i, o, c), u| (n + 1, i + u.input, o + u.output, c + u.cost))
}

pub fn now() -> i64 {
    std::time::SystemTime::now().duration_since(std::time::UNIX_EPOCH).map(|d| d.as_secs() as i64).unwrap_or(0)
}

/// Unix seconds of today's local midnight.
pub fn today_start() -> i64 {
    let t = now();
    let off = local_offset(t);
    let local = t + off;
    local - local.rem_euclid(86_400) - off
}

/// Minutes since local midnight.
pub fn local_minute() -> u32 {
    let t = now();
    ((t + local_offset(t)).rem_euclid(86_400) / 60) as u32
}

fn local_offset(t: i64) -> i64 {
    // SAFETY: localtime_r writes into the struct we pass.
    unsafe {
        let mut tm: libc::tm = std::mem::zeroed();
        let tt = t as libc::time_t;
        libc::localtime_r(&tt, &mut tm);
        tm.tm_gmtoff
    }
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn a_card_survives_its_message() {
        let c = Card {
            kind: Kind::Post,
            title: "Layer rules after the new config format".into(),
            url: "https://reddit.com/r/hyprland/x".into(),
            source: Source { kind: "reddit".into(), name: "r/hyprland".into() },
            summary: "Blocks instead of lines.".into(),
            why: "A breaking change.".into(),
            ..Default::default()
        };
        let text = c.encode();
        assert!(text.starts_with("🗞 Layer rules"));
        assert!(Card::words(&text).ends_with("https://reddit.com/r/hyprland/x"));
        assert_eq!(Card::decode(&text), Some(c));
        assert!(is_card(&text));
        assert!(!is_card("just text"));
    }

    #[test]
    fn recipe_diff_and_schedule() {
        let a = Recipe { name: "x".into(), looks_for: vec!["config changes".into()], ..Default::default() };
        let mut b = a.clone();
        b.looks_for.push("migrations".into());
        b.skips.push("screenshots".into());
        let (plus, minus) = a.diff(&b);
        assert_eq!(plus, vec!["looks for: migrations".to_owned(), "skips: screenshots".to_owned()]);
        assert!(minus.is_empty());
        // 08:00, 14:00, 20:00; at 13:00 the next is in an hour; at 21:00, at 08:00.
        assert_eq!(a.minutes_to_next(13 * 60), Some(60));
        assert_eq!(a.minutes_to_next(21 * 60), Some(11 * 60));
    }

    #[test]
    fn seen_is_bounded() {
        let mut s = State::default();
        s.mark_seen("c", (0..2100).map(|i| format!("u{i}")));
        assert_eq!(s.seen["c"].len(), 2000);
        assert!(s.is_seen("c", "u2099"));
        assert!(!s.is_seen("c", "u0"));
    }
}
