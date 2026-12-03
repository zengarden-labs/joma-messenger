//! One run of a channel: collect (no model) → score (scout) → write (writer) → cards.
//! Also learning from reactions and finding more on a topic. Blocking: call it from a
//! thread.

use serde_json::{json, Value};

use super::llm;
use super::sources::{self, Item};
use super::{Card, Feedback, Kind, Learned, Link, Recipe, Role, Roles, Source, Usage};

/// What a run did.
#[derive(Debug, Clone, Default)]
pub struct RunOut {
    /// Items the sources had that were new.
    pub found: usize,
    pub cards: Vec<Card>,
    pub usage: Vec<Usage>,
    pub errors: Vec<String>,
    /// URLs to remember as seen (all judged, posted or not).
    pub seen: Vec<String>,
}

/// Items not older than this make a run, unless the recipe takes old posts too.
const FRESH_DAYS: i64 = 7;
const MAX_ITEMS: usize = 60;
const PASS: i64 = 6;

fn list(items: &[Item]) -> String {
    let mut s = String::new();
    for (i, it) in items.iter().enumerate() {
        s += &format!("[{i}] {} — {} ({})", it.title, it.source.name, it.source.kind);
        if !it.meta.is_empty() {
            s += &format!(" · {}", it.meta);
        }
        s += &format!("\n    {}\n", it.url);
        if !it.snippet.is_empty() {
            s += &format!("    {}\n", it.snippet);
        }
    }
    s
}

fn liked(feedback: &[Feedback]) -> String {
    let up: Vec<&str> = feedback.iter().filter(|f| f.emoji == "👍" || f.emoji == "❤️" || f.emoji == "🔥").map(|f| f.title.as_str()).collect();
    let down: Vec<&str> = feedback.iter().filter(|f| f.emoji == "👎").map(|f| f.title.as_str()).collect();
    let mut s = String::new();
    if !up.is_empty() {
        s += &format!("The reader liked: {}\n", up.iter().rev().take(15).cloned().collect::<Vec<_>>().join(" | "));
    }
    if !down.is_empty() {
        s += &format!("The reader disliked: {}\n", down.iter().rev().take(15).cloned().collect::<Vec<_>>().join(" | "));
    }
    s
}

/// Everything the sources have that `seen` does not know, newest first. Sources that
/// refuse to be read (Reddit does, from some places, without its API key) become web
/// searches for the scout, in `searches`.
pub fn collect(recipe: &Recipe, seen: &dyn Fn(&str) -> bool, errors: &mut Vec<String>, searches: &mut Vec<String>) -> Vec<Item> {
    let mut items: Vec<Item> = vec![];
    let fresh = super::now() - FRESH_DAYS * 86_400;
    for s in recipe.sources.iter().filter(|s| s.kind != "web") {
        match sources::collect(s) {
            Ok(v) => items.extend(v),
            Err(_) if s.kind == "reddit" => {
                let sub = s.target.trim().trim_start_matches("r/");
                searches.push(match sub.strip_prefix("search:") {
                    Some(q) => format!("reddit {q}"),
                    None => format!("recent threads on reddit.com/r/{sub} about {}", recipe.looks_for.join(", ")),
                });
            }
            Err(e) => errors.push(format!("{} {}: {e:#}", s.kind, s.target)),
        }
    }
    items.retain(|i| !seen(&i.url) && (recipe.include_old || i.published == 0 || i.published >= fresh));
    let mut urls = std::collections::HashSet::new();
    items.retain(|i| urls.insert(i.url.clone()));
    items.sort_by(|a, b| b.published.cmp(&a.published));
    items.truncate(MAX_ITEMS);
    items
}

/// The scout searches the web for the recipe's `web` sources and `extra` queries (or a
/// `topic`).
fn web_search(recipe: &Recipe, roles: &Roles, topic: Option<&str>, extra: &[String], seen: &dyn Fn(&str) -> bool, out: &mut RunOut) -> Vec<Item> {
    let queries: Vec<String> = match topic {
        Some(t) => vec![t.to_owned()],
        None => recipe.sources.iter().filter(|s| s.kind == "web").map(|s| s.target.clone()).chain(extra.iter().cloned()).collect(),
    };
    if queries.is_empty() {
        return vec![];
    }
    let prompt = format!(
        "{}\nSearch the web for recent, substantial pages on: {}.\nReturn up to 8 distinct pages (articles, posts, videos, \
         discussions), each with its real URL, title, a one-line snippet and the site's name. Prefer primary sources.",
        recipe.brief(),
        queries.join("; ")
    );
    let schema = json!({"type":"object","properties":{"items":{"type":"array","items":{"type":"object","properties":{
        "title":{"type":"string"},"url":{"type":"string"},"snippet":{"type":"string"},"site":{"type":"string"}},
        "required":["title","url"]}}},"required":["items"]});
    match llm::call(Role::Scout, roles.get(Role::Scout), &prompt, &schema, true) {
        Ok(a) => {
            out.usage.push(a.usage);
            a.value["items"]
                .as_array()
                .into_iter()
                .flatten()
                .filter_map(|v| {
                    let url = v["url"].as_str()?.to_owned();
                    (!seen(&url) && url.starts_with("http")).then(|| Item {
                        title: v["title"].as_str().unwrap_or_default().to_owned(),
                        snippet: v["snippet"].as_str().unwrap_or_default().to_owned(),
                        source: Source {
                            kind: if url.contains("youtube.com") || url.contains("youtu.be") {
                                "youtube".into()
                            } else if url.contains("reddit.com") {
                                "reddit".into()
                            } else {
                                "web".into()
                            },
                            name: v["site"].as_str().unwrap_or_default().to_owned(),
                        },
                        url,
                        ..Default::default()
                    })
                })
                .collect()
        }
        Err(e) => {
            out.errors.push(format!("web search: {e:#}"));
            vec![]
        }
    }
}

/// The scout scores items against the recipe: those that pass, best first.
fn score(recipe: &Recipe, roles: &Roles, feedback: &[Feedback], items: Vec<Item>, out: &mut RunOut) -> Vec<Item> {
    if items.is_empty() {
        return items;
    }
    let prompt = format!(
        "{}{}\nScore each item from 0 to 10 for this channel's reader: 10 = exactly what the channel is for, 0 = off topic \
         or in its skip list. Be strict: most items should score under 6.\n\nItems:\n{}",
        recipe.brief(),
        liked(feedback),
        list(&items)
    );
    let schema = json!({"type":"object","properties":{"scores":{"type":"array","items":{"type":"object","properties":{
        "i":{"type":"integer"},"score":{"type":"integer"}},"required":["i","score"]}}},"required":["scores"]});
    let a = match llm::call(Role::Scout, roles.get(Role::Scout), &prompt, &schema, false) {
        Ok(a) => a,
        Err(e) => {
            out.errors.push(format!("scoring: {e:#}"));
            return vec![];
        }
    };
    out.usage.push(a.usage);
    let mut scored: Vec<(i64, usize)> =
        a.value["scores"].as_array().into_iter().flatten().filter_map(|s| Some((s["score"].as_i64()?, s["i"].as_u64()? as usize))).filter(|(s, i)| *s >= PASS && *i < items.len()).collect();
    scored.sort_by(|a, b| b.0.cmp(&a.0));
    let mut taken = std::collections::HashSet::new();
    scored.into_iter().filter(|(_, i)| taken.insert(*i)).map(|(_, i)| items[i].clone()).collect()
}

/// The writer reads what passed and writes the cards: posts, and stories where several
/// items (or what it finds next to them) tell one thing.
fn write(recipe: &Recipe, roles: &Roles, items: &[Item], asked: bool, out: &mut RunOut) -> Vec<Card> {
    if items.is_empty() {
        return vec![];
    }
    let prompt = format!(
        "{}\nWrite feed cards for these items. Open a page when the snippet is not enough (for a YouTube video, its page or \
         transcript). For each card: a title (yours, clear, no clickbait), a summary of 2-3 sentences with the substance, \
         and \"why\": one short line telling the reader why this is for them, tied to the recipe. When two or more items \
         tell the same thing, make one \"story\" card listing them (and other good links you find); a story may also add \
         a \"wiki\" list of terms a reader may not know with their Wikipedia URL. Give \"image\" only when you saw a real \
         picture URL for it. At most {} cards.\n\nItems:\n{}",
        recipe.brief(),
        recipe.max_posts,
        list(items)
    );
    let link = json!({"type":"object","properties":{"title":{"type":"string"},"url":{"type":"string"}},"required":["title","url"]});
    let schema = json!({"type":"object","properties":{"cards":{"type":"array","items":{"type":"object","properties":{
        "kind":{"type":"string","enum":["post","story"]},"items":{"type":"array","items":{"type":"integer"}},
        "title":{"type":"string"},"summary":{"type":"string"},"why":{"type":"string"},"image":{"type":"string"},
        "links":{"type":"array","items":link},"wiki":{"type":"array","items":link}},
        "required":["kind","items","title","summary","why"]}}},"required":["cards"]});
    let a = match llm::call(Role::Writer, roles.get(Role::Writer), &prompt, &schema, true) {
        Ok(a) => a,
        Err(e) => {
            out.errors.push(format!("writing: {e:#}"));
            return vec![];
        }
    };
    out.usage.push(a.usage);
    cards_from(&a.value, items, recipe, asked)
}

fn links(v: &Value) -> Vec<Link> {
    v.as_array()
        .into_iter()
        .flatten()
        .filter_map(|l| {
            let url = l["url"].as_str()?.to_owned();
            url.starts_with("http").then(|| Link { title: l["title"].as_str().unwrap_or(&url).to_owned(), url, kind: String::new() })
        })
        .collect()
}

/// The writer's answer as cards, filled from the items it names.
pub fn cards_from(v: &Value, items: &[Item], recipe: &Recipe, asked: bool) -> Vec<Card> {
    let mut cards = vec![];
    for c in v["cards"].as_array().into_iter().flatten().take(recipe.max_posts.max(1) as usize) {
        let idx: Vec<&Item> = c["items"].as_array().into_iter().flatten().filter_map(|i| items.get(i.as_u64()? as usize)).collect();
        let Some(first) = idx.first() else { continue };
        let story = c["kind"].as_str() == Some("story") && idx.len() + c["links"].as_array().map_or(0, Vec::len) > 1;
        let mut ls: Vec<Link> = if story { idx.iter().map(|i| Link { title: i.title.clone(), url: i.url.clone(), kind: i.source.kind.clone() }).collect() } else { vec![] };
        for l in links(&c["links"]) {
            if !ls.iter().any(|x| x.url == l.url) && l.url != first.url {
                ls.push(l);
            }
        }
        let image = Some(first.image.clone()).filter(|i| !i.is_empty()).or_else(|| idx.iter().map(|i| i.image.clone()).find(|i| !i.is_empty())).or_else(|| c["image"].as_str().filter(|i| i.starts_with("http")).map(str::to_owned)).unwrap_or_default();
        let mut wiki = links(&c["wiki"]);
        wiki.retain(|w| w.url.contains("wikipedia.org"));
        cards.push(Card {
            kind: if story { Kind::Story } else { Kind::Post },
            title: c["title"].as_str().filter(|t| !t.is_empty()).unwrap_or(&first.title).to_owned(),
            url: if story && !first.discussion.is_empty() { first.url.clone() } else { first.url.clone() },
            source: first.source.clone(),
            image,
            summary: c["summary"].as_str().unwrap_or_default().to_owned(),
            why: c["why"].as_str().unwrap_or_default().to_owned(),
            meta: first.meta.clone(),
            links: ls,
            wiki,
            asked,
            channel: recipe.name.clone(),
            ..Default::default()
        });
    }
    cards
}

/// Pictures for cards whose sources gave none: the page's og:image.
fn add_images(cards: &mut [Card]) {
    for c in cards.iter_mut().filter(|c| c.image.is_empty()) {
        if let Some(i) = sources::page_image(&c.url) {
            c.image = i;
        }
    }
}

/// A scheduled run (or `run now`): new items from the sources, scored, written.
pub fn run(recipe: &Recipe, roles: &Roles, seen: &dyn Fn(&str) -> bool, feedback: &[Feedback]) -> RunOut {
    let mut out = RunOut::default();
    let mut searches = vec![];
    let mut items = collect(recipe, seen, &mut out.errors, &mut searches);
    let web = web_search(recipe, roles, None, &searches, seen, &mut out);
    items.extend(web);
    out.found = items.len();
    out.seen = items.iter().map(|i| i.url.clone()).collect();
    let passed = score(recipe, roles, feedback, items, &mut out);
    let take: Vec<Item> = passed.into_iter().take(recipe.max_posts as usize * 2).collect();
    out.cards = write(recipe, roles, &take, false, &mut out);
    add_images(&mut out.cards);
    out
}

/// "Find more on this": a web search on the topic, written as cards marked asked.
pub fn more(recipe: &Recipe, roles: &Roles, topic: &str, seen: &dyn Fn(&str) -> bool) -> RunOut {
    let mut out = RunOut::default();
    let items = web_search(recipe, roles, Some(topic), &[], seen, &mut out);
    out.found = items.len();
    out.seen = items.iter().map(|i| i.url.clone()).collect();
    let mut r = recipe.clone();
    r.max_posts = r.max_posts.min(3);
    out.cards = write(&r, roles, &items, true, &mut out);
    add_images(&mut out.cards);
    out
}

/// Lines to learn from reactions: at most two, more of or less of.
pub fn learn(recipe: &Recipe, roles: &Roles, feedback: &[Feedback], usage: &mut Vec<Usage>) -> Vec<Learned> {
    if feedback.len() < 3 {
        return vec![];
    }
    let prompt = format!(
        "{}{}\nFrom these reactions, write at most two short lines the channel should learn: what to show more of, or \
         less of. Only lines not already in the recipe. None if the reactions say nothing clear.",
        recipe.brief(),
        liked(feedback)
    );
    let schema = json!({"type":"object","properties":{"lines":{"type":"array","items":{"type":"object","properties":{
        "text":{"type":"string"},"more":{"type":"boolean"}},"required":["text","more"]}}},"required":["lines"]});
    let Ok(a) = llm::call(Role::Scout, roles.get(Role::Scout), &prompt, &schema, false) else { return vec![] };
    usage.push(a.usage);
    let ups = feedback.iter().filter(|f| f.emoji != "👎").count();
    let downs = feedback.len() - ups;
    a.value["lines"]
        .as_array()
        .into_iter()
        .flatten()
        .take(2)
        .filter_map(|l| {
            let plus = l["more"].as_bool()?;
            Some(Learned { text: l["text"].as_str()?.to_owned(), plus, at: super::now(), cause: if plus { format!("{ups} 👍") } else { format!("{downs} 👎") } })
        })
        .collect()
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn writer_answer_becomes_cards() {
        let items = vec![
            Item { url: "https://a".into(), title: "A".into(), source: Source { kind: "hn".into(), name: "Hacker News".into() }, meta: "1 points".into(), ..Default::default() },
            Item { url: "https://b".into(), title: "B".into(), image: "https://b/i.png".into(), source: Source { kind: "rss".into(), name: "Blog".into() }, ..Default::default() },
        ];
        let v = json!({"cards":[
            {"kind":"post","items":[0],"title":"A, clearly","summary":"S","why":"W"},
            {"kind":"story","items":[0,1],"title":"T","summary":"S2","why":"W2","links":[{"title":"C","url":"https://c"}],
             "wiki":[{"title":"Glyph","url":"https://en.wikipedia.org/wiki/Glyph"},{"title":"x","url":"https://evil"}]},
            {"kind":"post","items":[9],"title":"none","summary":"","why":""}]});
        let r = Recipe { name: "Rust".into(), ..Default::default() };
        let c = cards_from(&v, &items, &r, false);
        assert_eq!(c.len(), 2);
        assert_eq!(c[0].kind, Kind::Post);
        assert_eq!(c[0].title, "A, clearly");
        assert_eq!(c[0].meta, "1 points");
        assert_eq!(c[1].kind, Kind::Story);
        assert_eq!(c[1].links.len(), 3);
        assert_eq!(c[1].image, "https://b/i.png");
        assert_eq!(c[1].wiki.len(), 1);
        assert_eq!(c[1].channel, "Rust");
    }
}
