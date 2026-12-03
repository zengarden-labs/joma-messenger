//! What the Feed tab shows and what its clicks do (render/feed.rs draws it).

use std::cell::RefCell;
use std::collections::{HashMap, HashSet};
use std::path::PathBuf;

use gpui::{Context, Window};

use super::{Card, Kind, Recipe};
use crate::app::{AppMsg, Joma, Mode};
use crate::model::{bare_uri, MsgKind, Reaction};

#[derive(Default)]
pub struct FeedUi {
    /// The channel shown (its conversation); `None`: all channels.
    pub channel: Option<String>,
    /// "invite" is open on the channel's page.
    pub inviting: bool,
    /// The @joma panel (its channel chat) is open on the right.
    pub joma_open: bool,
    /// The next message in the panel answers this one (a draft to change).
    pub joma_reply: Option<String>,
    /// The live chat's open thread (its first message); `Some("")`: the newest, just
    /// asked; `None`: a new thread.
    pub live_thread: Option<String>,
    /// Messages the @joma panel showed last (it follows the newest).
    pub joma_seen: usize,
    /// Only what we liked.
    pub liked: bool,
    /// The comments shown on the right: (conversation, card message).
    pub thread: Option<(String, String)>,
    /// "send to…" is open for this card.
    pub sending: Option<(String, String)>,
    /// Pictures by URL: the file, or `None` when it could not be fetched.
    pub images: HashMap<String, Option<PathBuf>>,
    /// Pictures the last frame wanted.
    pub want: RefCell<HashSet<String>>,
    fetching: HashSet<String>,
    /// Cards read from messages, by message id.
    cards: RefCell<HashMap<String, Option<Card>>>,
    /// Recipes opened in an editor: channel → (file, its time when written).
    pub editing: HashMap<String, (PathBuf, std::time::SystemTime)>,
    /// Followed channels turned off here.
    pub hidden: HashSet<String>,
}

/// One card in the feed.
#[derive(Clone)]
pub struct Item {
    pub conv: String,
    pub msg: String,
    pub ts: i64,
    pub card: Card,
    pub reactions: Vec<Reaction>,
    pub comments: usize,
}

/// A channel the Feed tab lists.
#[derive(Clone)]
pub struct ChannelRow {
    pub conv: String,
    pub name: String,
    /// Ours (@joma runs it here), or someone else's we follow.
    pub own: bool,
    pub on: bool,
    pub unread: u32,
    /// Whose it is, for one we follow.
    pub by: String,
}

fn hidden_path() -> PathBuf {
    super::dir().join("hidden.json")
}

impl FeedUi {
    pub fn load_hidden(&mut self) {
        self.hidden = std::fs::read_to_string(hidden_path()).ok().and_then(|s| serde_json::from_str(&s).ok()).unwrap_or_default();
    }

    fn save_hidden(&self) {
        let _ = std::fs::create_dir_all(super::dir());
        let _ = std::fs::write(hidden_path(), serde_json::to_string(&self.hidden).unwrap_or_default());
    }

    /// The card a message carries (decoded once).
    pub fn card(&self, id: &str, text: &str) -> Option<Card> {
        if let Some(c) = self.cards.borrow().get(id) {
            return c.clone();
        }
        let c = Card::decode(text);
        self.cards.borrow_mut().insert(id.to_owned(), c.clone());
        c
    }

    /// A picture's file, asking for it when it is not here yet.
    pub fn image(&self, url: &str) -> Option<PathBuf> {
        if url.is_empty() {
            return None;
        }
        match self.images.get(url) {
            Some(p) => p.clone(),
            None => {
                self.want.borrow_mut().insert(url.to_owned());
                None
            }
        }
    }
}

impl Joma {
    /// The channels: ours first (in @joma's order), then those we follow.
    pub fn feed_channels(&self) -> Vec<ChannelRow> {
        let own: Vec<(String, bool)> = self.feed.as_ref().map(|a| a.state.channels.iter().map(|c| (c.id.clone(), c.on)).collect()).unwrap_or_default();
        let mut rows = vec![];
        for (id, on) in &own {
            if let Some(c) = self.model.conversations.get(id) {
                rows.push(ChannelRow { conv: id.clone(), name: c.title.clone(), own: true, on: *on, unread: c.unread, by: String::new() });
            } else if let Some(ch) = self.feed.as_ref().and_then(|a| a.state.channel(id)) {
                rows.push(ChannelRow { conv: id.clone(), name: ch.recipe.name.clone(), own: true, on: *on, unread: 0, by: String::new() });
            }
        }
        let agent = self.feed.as_ref().map(|a| a.state.agent_uri.clone()).unwrap_or_default();
        let mut others: Vec<ChannelRow> = self
            .model
            .conversations
            .values()
            .filter(|c| c.is_channel() && !c.request && !own.iter().any(|(id, _)| *id == c.id))
            .map(|c| {
                // A channel is started by its owner's @joma; the other member is the owner.
                let by = c.channel_owner().map(|o| self.model.name_of(o)).or_else(|| c.peers.iter().find(|p| **p != agent).map(|p| self.model.name_of(p))).unwrap_or_default();
                ChannelRow { conv: c.id.clone(), name: c.title.clone(), own: false, on: !self.feed_ui.hidden.contains(&c.id), unread: c.unread, by }
            })
            .collect();
        others.sort_by(|a, b| a.name.to_lowercase().cmp(&b.name.to_lowercase()));
        rows.extend(others);
        rows
    }

    /// Unread posts in channels that are on.
    pub fn feed_unread(&self) -> u32 {
        self.feed_channels().iter().filter(|c| c.on).map(|c| c.unread).sum()
    }

    /// The cards to show: one channel's, or every channel's that is on; newest first.
    pub fn feed_items(&self) -> Vec<Item> {
        let rows = self.feed_channels();
        let shown: Vec<&ChannelRow> = match &self.feed_ui.channel {
            Some(id) => rows.iter().filter(|r| r.conv == *id).collect(),
            None => rows.iter().filter(|r| r.on).collect(),
        };
        let mut items = vec![];
        for r in shown {
            let Some(c) = self.model.conversations.get(&r.conv) else { continue };
            for m in c.messages.iter().filter(|m| m.kind == MsgKind::Card && m.reply_to.is_none()) {
                let Some(card) = self.feed_ui.card(&m.id, &m.text) else { continue };
                if !matches!(card.kind, Kind::Post | Kind::Story) {
                    continue;
                }
                if self.feed_ui.liked && !m.reactions.iter().any(|x| bare_uri(&x.author) == self.model.me && x.emoji != "👎") {
                    continue;
                }
                let comments = c.messages.iter().filter(|x| x.reply_to.as_deref() == Some(m.id.as_str())).count();
                items.push(Item { conv: r.conv.clone(), msg: m.id.clone(), ts: m.ts, card, reactions: m.reactions.clone(), comments });
            }
        }
        items.sort_by(|a, b| b.ts.cmp(&a.ts));
        items.truncate(200);
        items
    }

    /// A channel's recipe: ours from @joma, someone else's from the latest recipe card.
    pub fn feed_recipe(&self, conv: &str) -> Option<(Recipe, bool)> {
        if let Some(ch) = self.feed.as_ref().and_then(|a| a.state.channel(conv)) {
            return Some((ch.recipe.clone(), true));
        }
        let c = self.model.conversations.get(conv)?;
        c.messages.iter().rev().filter(|m| m.kind == MsgKind::Card).find_map(|m| self.feed_ui.card(&m.id, &m.text).and_then(|c| c.recipe)).map(|r| (r, false))
    }

    pub fn feed_select(&mut self, channel: Option<String>, cx: &mut Context<Self>) {
        self.feed_ui.channel = channel;
        self.feed_ui.thread = None;
        if self.mode == Mode::Comment && !self.feed_ui.joma_open {
            self.mode = Mode::Chat;
            self.configure_inputs(cx);
        }
        self.feed_ui.sending = None;
        self.feed_mark_read();
        cx.notify();
    }

    /// The posts shown count as read.
    pub fn feed_mark_read(&mut self) {
        let ids: Vec<String> = match &self.feed_ui.channel {
            Some(id) => vec![id.clone()],
            None => self.feed_channels().into_iter().filter(|c| c.on).map(|c| c.conv).collect(),
        };
        for id in ids {
            self.mark_read_pub(&id);
        }
    }

    pub fn feed_thread(&mut self, conv: &str, msg: &str, window: &mut Window, cx: &mut Context<Self>) {
        let same = self.feed_ui.thread.as_ref().is_some_and(|(c, m)| c == conv && m == msg);
        self.feed_ui.thread = if same { None } else { Some((conv.to_owned(), msg.to_owned())) };
        self.feed_ui.joma_open = false;
        if self.feed_ui.thread.is_some() {
            self.set_mode(Mode::Comment, window, cx);
        } else if self.mode == Mode::Comment {
            self.set_mode(Mode::Chat, window, cx);
        }
        cx.notify();
    }

    /// Enter in the comment field.
    pub fn feed_comment_submit(&mut self, text: String, cx: &mut Context<Self>) {
        let Some((conv, msg)) = self.feed_ui.thread.clone() else { return };
        if text.trim().is_empty() {
            return;
        }
        match joma_jami::send_message(&self.model.account, &conv, text.trim(), &msg) {
            Ok(()) => self.input.update(cx, |c, cx| c.clear(cx)),
            Err(e) => self.show_flash(format!("not sent: {e}"), cx),
        }
        cx.notify();
    }

    pub fn feed_react(&mut self, conv: &str, msg: &str, emoji: &str, cx: &mut Context<Self>) {
        self.react_in(conv, msg, emoji, cx);
    }

    /// Open a link in the browser (not from a test profile).
    pub fn feed_open(&mut self, url: &str, cx: &mut Context<Self>) {
        if !url.starts_with("http") {
            return;
        }
        if crate::app::own_profile() {
            return self.show_flash(format!("would open {url} (skipped in a test profile)"), cx);
        }
        let _ = std::process::Command::new("xdg-open").arg(url).stdout(std::process::Stdio::null()).stderr(std::process::Stdio::null()).spawn();
    }

    /// "send to…": the card into a chat.
    pub fn feed_send_to(&mut self, conv: &str, msg: &str, target: &str, cx: &mut Context<Self>) {
        let text = self.model.conversations.get(conv).and_then(|c| c.messages.iter().find(|m| m.id == msg)).map(|m| m.text.clone());
        self.feed_ui.sending = None;
        let Some(mut text) = text else { return };
        // It arrives as the same card, without being part of a channel's thread.
        if let Some(mut c) = Card::decode(&text) {
            c.asked = false;
            text = c.encode();
        }
        let title = self.model.conversations.get(target).map(|c| c.title.clone()).unwrap_or_default();
        match joma_jami::send_message(&self.model.account, target, &text, "") {
            Ok(()) => self.show_flash(format!("sent to {title}"), cx),
            Err(e) => self.show_flash(format!("not sent: {e}"), cx),
        }
        cx.notify();
    }

    /// A channel on or off: ours stops running; one we follow leaves the feed.
    pub fn feed_toggle(&mut self, conv: &str, cx: &mut Context<Self>) {
        let own = self.feed.as_ref().and_then(|a| a.state.channel(conv)).map(|c| c.on);
        match own {
            Some(on) => {
                if let Some(a) = self.feed.as_mut() {
                    a.set_on(conv, !on);
                }
            }
            None => {
                if !self.feed_ui.hidden.remove(conv) {
                    self.feed_ui.hidden.insert(conv.to_owned());
                }
                self.feed_ui.save_hidden();
            }
        }
        cx.notify();
    }

    /// "invite": a contact follows the channel (@joma adds them to it).
    pub fn feed_invite(&mut self, conv: &str, uri: &str, cx: &mut Context<Self>) {
        self.feed_ui.inviting = false;
        let name = self.model.name_of(uri);
        let r = match self.feed.as_mut() {
            Some(a) => a.invite(conv, uri),
            None => return,
        };
        match r {
            Ok(()) => self.show_flash(format!("{name} is invited: the channel appears in their feed once they accept"), cx),
            Err(e) => self.show_flash(format!("not invited: {e}"), cx),
        }
        cx.notify();
    }

    pub fn feed_run(&mut self, conv: &str, cx: &mut Context<Self>) {
        if let Some(a) = self.feed.as_mut() {
            a.run(conv, None);
            if let Some(e) = a.error.take() {
                self.show_flash(e, cx);
            } else {
                self.show_flash("running: the posts arrive in a minute or two", cx);
            }
        }
        cx.notify();
    }

    /// The × on a learned line.
    pub fn feed_unlearn(&mut self, conv: &str, i: usize, cx: &mut Context<Self>) {
        if let Some(a) = self.feed.as_mut() {
            a.edit(conv, |r| {
                if i < r.learned.len() {
                    r.learned.remove(i);
                }
            });
        }
        cx.notify();
    }

    /// "edit": the recipe as JSON in the text editor; saving it changes the channel.
    pub fn feed_edit_recipe(&mut self, conv: &str, cx: &mut Context<Self>) {
        let Some(r) = self.feed.as_ref().and_then(|a| a.state.channel(conv)).map(|c| c.recipe.clone()) else { return };
        let dir = super::dir().join("edit");
        let _ = std::fs::create_dir_all(&dir);
        let path = dir.join(format!("{}.json", r.name.chars().map(|c| if c.is_alphanumeric() { c } else { '-' }).collect::<String>()));
        if std::fs::write(&path, serde_json::to_string_pretty(&r).unwrap_or_default()).is_err() {
            return self.show_flash("could not write the recipe file", cx);
        }
        let mtime = std::fs::metadata(&path).and_then(|m| m.modified()).unwrap_or(std::time::SystemTime::UNIX_EPOCH);
        self.feed_ui.editing.insert(conv.to_owned(), (path.clone(), mtime));
        self.open_outside_checked(&path, cx);
        self.show_flash(format!("editing {}: save the file and the channel follows", path.display()), cx);
    }

    /// Recipes saved in the editor since; pictures the feed is waiting for.
    pub fn feed_poll(&mut self, cx: &mut Context<Self>) {
        let edits: Vec<(String, PathBuf, std::time::SystemTime)> = self.feed_ui.editing.iter().map(|(c, (p, t))| (c.clone(), p.clone(), *t)).collect();
        for (conv, path, was) in edits {
            let Ok(now) = std::fs::metadata(&path).and_then(|m| m.modified()) else { continue };
            if now <= was {
                continue;
            }
            self.feed_ui.editing.insert(conv.clone(), (path.clone(), now));
            match std::fs::read_to_string(&path).map_err(anyhow::Error::from).and_then(|s| Ok(serde_json::from_str::<Recipe>(&s)?)) {
                Ok(r) => {
                    if let Some(a) = self.feed.as_mut() {
                        a.edit(&conv, |old| *old = r);
                    }
                    self.show_flash("recipe saved", cx);
                }
                Err(e) => self.show_flash(format!("the recipe file does not read: {e}"), cx),
            }
        }
        let want: Vec<String> = self.feed_ui.want.borrow_mut().drain().collect();
        for url in want {
            if self.feed_ui.images.contains_key(&url) || !self.feed_ui.fetching.insert(url.clone()) {
                continue;
            }
            let tx = self.tx.clone();
            std::thread::spawn(move || {
                let p = super::sources::cache_image(&url);
                let _ = tx.unbounded_send(AppMsg::FeedImage(url, p));
            });
        }
    }

    /// @joma's chat is there on our side too (its request accepted).
    pub fn joma_ready(&self) -> bool {
        self.feed.as_ref().is_some_and(|a| a.ready() && self.model.conversations.get(&a.state.chat).is_some_and(|c| !c.request))
    }

    /// The @joma chat's board: a word sent as if typed.
    pub fn joma_say(&mut self, text: &str, reply_to: &str, cx: &mut Context<Self>) -> bool {
        let Some(chat) = self.feed.as_ref().map(|a| a.state.chat.clone()).filter(|_| self.joma_ready()) else {
            self.show_flash("@joma's chat is not ready yet", cx);
            return false;
        };
        let ok = match joma_jami::send_message(&self.model.account, &chat, text, reply_to) {
            Ok(()) => true,
            Err(e) => {
                self.show_flash(format!("not sent: {e}"), cx);
                false
            }
        };
        cx.notify();
        ok
    }

    /// Is this the @joma chat (channels)?
    pub fn is_joma_chat(&self, conv: &str) -> bool {
        self.feed.as_ref().is_some_and(|a| !a.state.chat.is_empty() && a.state.chat == conv)
    }

    /// Is this @joma's live chat?
    pub fn is_joma_live(&self, conv: &str) -> bool {
        self.feed.as_ref().is_some_and(|a| !a.state.live.is_empty() && a.state.live == conv)
    }

    /// The live chat's threads: (first message id, its title, newest activity), newest first.
    pub fn live_threads(&self) -> Vec<(String, String, i64)> {
        let Some(c) = self.feed.as_ref().and_then(|a| self.model.conversations.get(&a.state.live)) else { return vec![] };
        let mut v: Vec<(String, String, i64)> = c
            .messages
            .iter()
            .filter(|m| m.reply_to.is_none() && crate::model::bare_uri(&m.author) == self.model.me && m.kind == MsgKind::Text && !m.deleted)
            .map(|m| {
                let last = c.messages.iter().filter(|r| r.reply_to.as_deref() == Some(m.id.as_str())).map(|r| r.ts).max().unwrap_or(m.ts);
                let title: String = m.text.lines().next().unwrap_or("").chars().take(48).collect();
                (m.id.clone(), title, last)
            })
            .collect();
        v.sort_by(|a, b| b.2.cmp(&a.2));
        v
    }

    /// The open thread's first message (`Some("")` resolves to the newest thread).
    pub fn live_root(&self) -> Option<String> {
        match self.feed_ui.live_thread.as_deref() {
            None => None,
            Some("") => self.live_threads().into_iter().max_by_key(|t| t.2).map(|t| t.0),
            Some(id) => Some(id.to_owned()),
        }
    }

    /// Open the @joma panel in the Feed tab; `prefill` starts the message.
    pub fn joma_panel(&mut self, prefill: &str, window: &mut Window, cx: &mut Context<Self>) {
        if self.tab != crate::app::Tab::Feed {
            self.set_tab(crate::app::Tab::Feed, window, cx);
        }
        self.feed_ui.joma_open = true;
        self.feed_ui.joma_seen = 0;
        self.feed_ui.thread = None;
        self.set_mode(Mode::JomaChat, window, cx);
        if !prefill.is_empty() {
            let p = prefill.to_owned();
            self.input.update(cx, |c, cx| c.set_text(&p, cx));
        }
        if let Some(chat) = self.feed.as_ref().map(|a| a.state.chat.clone()) {
            self.mark_read_pub(&chat);
        }
        cx.notify();
    }

    pub fn joma_panel_close(&mut self, window: &mut Window, cx: &mut Context<Self>) {
        self.feed_ui.joma_open = false;
        self.feed_ui.joma_reply = None;
        if self.mode == Mode::JomaChat {
            self.set_mode(Mode::Chat, window, cx);
        }
        cx.notify();
    }
}

impl Joma {
    /// `joma feed …` (see `Request::Feed`).
    pub fn feed_request(&mut self, what: &str, arg: &str, text: &str, json: bool, cx: &mut Context<Self>) -> joma_quick::ipc::Reply {
        use joma_quick::ipc::Reply;
        use serde_json::json;
        let err = |m: &str| Reply::Error { message: m.to_owned() };
        if what == "setup" {
            if self.feed.is_some() {
                return Reply::Text { text: "@joma is set up already".into() };
            }
            self.setup_joma(cx);
            return match self.feed.as_ref() {
                Some(a) => Reply::Text { text: format!("@joma set up (account {}); its chat appears in a moment", a.state.agent) },
                None => err("could not set up @joma"),
            };
        }
        let find = |j: &Joma, name: &str| -> Option<String> {
            let n = name.trim().to_lowercase();
            j.feed_channels().into_iter().find(|c| c.conv == name || c.name.to_lowercase() == n).map(|c| c.conv)
        };
        match what {
            "channels" => {
                let rows = self.feed_channels();
                if json {
                    let v: Vec<_> = rows.iter().map(|r| json!({"id": r.conv, "name": r.name, "own": r.own, "on": r.on, "unread": r.unread, "by": r.by})).collect();
                    let ready = self.joma_ready();
                    return Reply::Text { text: serde_json::to_string(&json!({"joma": self.feed.as_ref().map(|a| json!({"ready": ready, "account": a.state.agent, "chat": a.state.chat})), "channels": v})).unwrap_or_default() };
                }
                let ready = self.joma_ready();
                let mut s = match self.feed.as_ref() {
                    Some(_) if ready => String::from("@joma: ready\n"),
                    Some(_) => String::from("@joma: being set up\n"),
                    None => String::from("@joma: not set up (joma feed setup)\n"),
                };
                for r in rows {
                    s += &format!("{}  {}{}{}  {}\n", if r.on { "on " } else { "off" }, r.name, if r.own { "" } else { " · by " }, r.by, r.conv);
                }
                Reply::Text { text: s.trim_end().to_owned() }
            }
            "posts" => {
                let keep = self.feed_ui.channel.clone();
                if !arg.is_empty() {
                    match find(self, arg) {
                        Some(c) => self.feed_ui.channel = Some(c),
                        None => return err("no such channel"),
                    }
                } else {
                    self.feed_ui.channel = None;
                }
                let n: usize = text.parse().unwrap_or(20);
                let items: Vec<Item> = self.feed_items().into_iter().take(n).collect();
                self.feed_ui.channel = keep;
                if json {
                    let v: Vec<_> = items
                        .iter()
                        .map(|i| json!({"id": i.msg, "channel": i.conv, "ts": i.ts, "card": i.card, "reactions": i.reactions.iter().map(|r| r.emoji.clone()).collect::<Vec<_>>(), "comments": i.comments}))
                        .collect();
                    return Reply::Text { text: serde_json::to_string(&v).unwrap_or_default() };
                }
                let s = items.iter().map(|i| format!("{}  [{}] {} · {}\n    {}", i.msg, i.card.source.kind, i.card.title, i.card.channel, i.card.url)).collect::<Vec<_>>().join("\n");
                Reply::Text { text: if s.is_empty() { "no posts".into() } else { s } }
            }
            "say" => {
                if !self.joma_ready() {
                    return err("@joma is not ready (joma feed setup, then wait for its chat)");
                }
                if self.joma_say(text, "", cx) {
                    Reply::Text { text: "sent to @joma".into() }
                } else {
                    err("not sent")
                }
            }
            "run" => {
                let Some(a) = self.feed.as_mut() else { return err("@joma is not set up") };
                if arg == "all" {
                    let ids: Vec<String> = a.state.channels.iter().filter(|c| c.on).map(|c| c.id.clone()).collect();
                    for id in &ids {
                        a.run(id, None);
                    }
                    return Reply::Text { text: format!("running {} channels", ids.len()) };
                }
                let Some(id) = a.state.find(arg).map(|c| c.id.clone()) else { return err("no such channel of yours") };
                a.run(&id, None);
                match a.error.take() {
                    Some(e) => err(&e),
                    None => Reply::Text { text: "running".into() },
                }
            }
            "on" | "off" => {
                let Some(id) = find(self, arg) else { return err("no such channel") };
                let on = self.feed_channels().into_iter().find(|c| c.conv == id).map(|c| c.on).unwrap_or(false);
                if on != (what == "on") {
                    self.feed_toggle(&id, cx);
                }
                Reply::Text { text: format!("{what}") }
            }
            "comment" | "react" => {
                let conv = self.model.conversations.values().find(|c| c.is_channel() && c.messages.iter().any(|m| m.id == arg)).map(|c| c.id.clone());
                let Some(conv) = conv else { return err("no such post") };
                if what == "react" {
                    self.feed_react(&conv, arg, text, cx);
                    return Reply::Done;
                }
                match joma_jami::send_message(&self.model.account, &conv, text, arg) {
                    Ok(()) => Reply::Done,
                    Err(e) => err(&e.to_string()),
                }
            }
            "usage" => {
                let Some(a) = self.feed.as_ref() else { return err("@joma is not set up") };
                if json {
                    let week = super::usage_since(&a.owner, super::today_start() - 6 * 86_400);
                    return Reply::Text { text: serde_json::to_string(&week).unwrap_or_default() };
                }
                Reply::Text { text: a.usage_text() }
            }
            "ask" => {
                // `arg`: the thread to ask in (its first message), or none for a new one.
                let Some(live) = self.feed.as_ref().map(|a| a.state.live.clone()).filter(|l| self.model.conversations.get(l).is_some_and(|c| !c.request)) else {
                    return err("@joma's live chat is not ready");
                };
                match joma_jami::send_message(&self.model.account, &live, text, arg) {
                    Ok(()) => Reply::Text { text: "asked @joma".into() },
                    Err(e) => err(&e.to_string()),
                }
            }
            "threads" => {
                let v = self.live_threads();
                if json {
                    let rows: Vec<_> = v.iter().map(|(id, title, ts)| json!({"id": id, "title": title, "ts": ts})).collect();
                    return Reply::Text { text: serde_json::to_string(&rows).unwrap_or_default() };
                }
                Reply::Text { text: if v.is_empty() { "no threads".into() } else { v.iter().map(|(id, t, _)| format!("{id}  {t}")).collect::<Vec<_>>().join("\n") } }
            }
            "invite" => {
                let Some(id) = self.feed.as_ref().and_then(|a| a.state.find(arg)).map(|c| c.id.clone()) else { return err("no such channel of yours") };
                let Some(uri) = self.model.contact_named(text) else { return err("no such contact") };
                let r = self.feed.as_mut().map(|a| a.invite(&id, &uri));
                match r {
                    Some(Ok(())) => Reply::Text { text: format!("invited {}", self.model.name_of(&uri)) },
                    Some(Err(e)) => err(&e.to_string()),
                    None => err("@joma is not set up"),
                }
            }
            "model" => {
                let Some(role) = super::Role::ALL.into_iter().find(|r| r.name() == arg) else { return err("role: scout, writer or chat") };
                let Some(a) = self.feed.as_mut() else { return err("@joma is not set up") };
                a.set_model(role, text);
                Reply::Text { text: format!("{arg}: {text}") }
            }
            _ => err("unknown feed command"),
        }
    }
}
