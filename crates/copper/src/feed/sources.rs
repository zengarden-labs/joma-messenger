//! Collecting what a channel's sources have, without a model: Hacker News (Algolia's
//! API), Reddit (its JSON listings), YouTube (a channel's feed), RSS and Atom (blogs,
//! news sites), GitHub releases (their Atom feed). Fetched with `curl` like the rest of
//! Copper. `web` sources are searched by the scout model instead (`run`).
//!
//! `COPPER_FEED_FIXTURES=<dir>` (tests) reads `<dir>/<kind>-<target>.json|xml` instead of
//! the network.

use std::process::Command;

use anyhow::{bail, Result};
use serde_json::Value;

use super::{Source, SourceSpec};

/// Something a source has, before any model saw it.
#[derive(Debug, Clone, Default, PartialEq)]
pub struct Item {
    pub url: String,
    pub title: String,
    pub source: Source,
    /// The first words of its text, for the scout.
    pub snippet: String,
    pub image: String,
    /// Points and comments, a video's length…
    pub meta: String,
    /// Unix seconds; 0 when unknown.
    pub published: i64,
    /// A discussion page next to the link (Hacker News, Reddit).
    pub discussion: String,
}

const UA: &str = "copper-feed/0.1 (+https://github.com/zengarden-labs/copper-messenger)";

fn fixture(name: &str) -> Option<String> {
    let dir = std::env::var_os("COPPER_FEED_FIXTURES")?;
    let safe: String = name.chars().map(|c| if c.is_ascii_alphanumeric() || c == '.' || c == '-' { c } else { '_' }).collect();
    Some(std::fs::read_to_string(std::path::Path::new(&dir).join(safe)).unwrap_or_default())
}

/// GET `url` as text.
pub fn get(url: &str) -> Result<String> {
    let out = Command::new("curl").args(["-fsSL", "--max-time", "20", "--max-filesize", "4000000", "-A", UA, url]).output()?;
    if !out.status.success() {
        bail!("could not fetch {url}");
    }
    Ok(String::from_utf8_lossy(&out.stdout).into_owned())
}

fn enc(s: &str) -> String {
    let mut o = String::new();
    for b in s.bytes() {
        match b {
            b'A'..=b'Z' | b'a'..=b'z' | b'0'..=b'9' | b'-' | b'_' | b'.' | b'~' => o.push(b as char),
            _ => o.push_str(&format!("%{b:02X}")),
        }
    }
    o
}

fn cut(s: &str, n: usize) -> String {
    let s = strip_tags(s);
    let s = s.split_whitespace().collect::<Vec<_>>().join(" ");
    if s.chars().count() <= n {
        s
    } else {
        s.chars().take(n).collect::<String>() + "…"
    }
}

/// Text without HTML tags and with the common entities read.
pub fn strip_tags(s: &str) -> String {
    let mut out = String::new();
    let mut inside = false;
    for c in s.chars() {
        match c {
            '<' => inside = true,
            '>' => inside = false,
            _ if !inside => out.push(c),
            _ => {}
        }
    }
    unescape(&out)
}

pub fn unescape(s: &str) -> String {
    s.replace("&amp;", "&").replace("&lt;", "<").replace("&gt;", ">").replace("&quot;", "\"").replace("&#39;", "'").replace("&#x27;", "'").replace("&nbsp;", " ")
}

/// Everything one source has now.
pub fn collect(spec: &SourceSpec) -> Result<Vec<Item>> {
    match spec.kind.as_str() {
        "hn" => hn(&spec.target),
        "reddit" => reddit(&spec.target),
        "youtube" => youtube(&spec.target, &spec.label),
        "rss" | "blog" => rss(&spec.target, &spec.label, "rss"),
        "github" => github(&spec.target),
        "web" => Ok(vec![]),
        k => bail!("unknown source kind {k}"),
    }
}

fn hn(query: &str) -> Result<Vec<Item>> {
    let url = if query.trim().is_empty() {
        "https://hn.algolia.com/api/v1/search?tags=front_page&hitsPerPage=40".to_owned()
    } else {
        let since = super::now() - 3 * 86_400;
        format!("https://hn.algolia.com/api/v1/search?tags=story&hitsPerPage=40&numericFilters=created_at_i%3E{since}&query={}", enc(query))
    };
    let text = match fixture(&format!("hn-{query}.json")) {
        Some(t) => t,
        None => get(&url)?,
    };
    Ok(parse_hn(&text))
}

pub fn parse_hn(text: &str) -> Vec<Item> {
    let v: Value = serde_json::from_str(text).unwrap_or_default();
    let mut out = vec![];
    for h in v["hits"].as_array().into_iter().flatten() {
        let id = h["objectID"].as_str().unwrap_or_default();
        let title = h["title"].as_str().unwrap_or_default();
        if id.is_empty() || title.is_empty() {
            continue;
        }
        let discussion = format!("https://news.ycombinator.com/item?id={id}");
        let url = h["url"].as_str().filter(|u| !u.is_empty()).map(str::to_owned).unwrap_or_else(|| discussion.clone());
        out.push(Item {
            url,
            title: title.to_owned(),
            source: Source { kind: "hn".into(), name: "Hacker News".into() },
            snippet: cut(h["story_text"].as_str().unwrap_or_default(), 300),
            meta: format!("{} points · {} comments", h["points"].as_i64().unwrap_or(0), h["num_comments"].as_i64().unwrap_or(0)),
            published: h["created_at_i"].as_i64().unwrap_or(0),
            discussion,
            ..Default::default()
        });
    }
    out
}

fn reddit(target: &str) -> Result<Vec<Item>> {
    let t = target.trim();
    let url = if let Some(q) = t.strip_prefix("search:") {
        format!("https://www.reddit.com/search.json?sort=new&limit=30&q={}", enc(q.trim()))
    } else {
        let sub = t.trim_start_matches("/").trim_start_matches("r/");
        format!("https://www.reddit.com/r/{sub}/hot.json?limit=30")
    };
    let text = match fixture(&format!("reddit-{t}.json")) {
        Some(x) => x,
        None => get(&url)?,
    };
    Ok(parse_reddit(&text))
}

pub fn parse_reddit(text: &str) -> Vec<Item> {
    let v: Value = serde_json::from_str(text).unwrap_or_default();
    let mut out = vec![];
    for c in v["data"]["children"].as_array().into_iter().flatten() {
        let d = &c["data"];
        if d["stickied"].as_bool() == Some(true) || d["over_18"].as_bool() == Some(true) {
            continue;
        }
        let title = d["title"].as_str().unwrap_or_default();
        let permalink = d["permalink"].as_str().unwrap_or_default();
        if title.is_empty() || permalink.is_empty() {
            continue;
        }
        let discussion = format!("https://www.reddit.com{permalink}");
        let link = d["url"].as_str().unwrap_or_default();
        // A self post links to itself: the discussion is the thing.
        let url = if link.is_empty() || link.contains("reddit.com/r/") || d["is_self"].as_bool() == Some(true) { discussion.clone() } else { link.to_owned() };
        let image = d["preview"]["images"][0]["source"]["url"]
            .as_str()
            .map(unescape)
            .or_else(|| d["thumbnail"].as_str().filter(|t| t.starts_with("http")).map(str::to_owned))
            .unwrap_or_default();
        out.push(Item {
            url,
            title: unescape(title),
            source: Source { kind: "reddit".into(), name: d["subreddit_name_prefixed"].as_str().unwrap_or("reddit").to_owned() },
            snippet: cut(d["selftext"].as_str().unwrap_or_default(), 300),
            image,
            meta: format!("{} ▲ · {} replies", d["ups"].as_i64().unwrap_or(0), d["num_comments"].as_i64().unwrap_or(0)),
            published: d["created_utc"].as_f64().unwrap_or(0.) as i64,
            discussion,
        });
    }
    out
}

/// A YouTube channel's id from its `@handle` page.
pub fn youtube_channel_id(handle: &str) -> Result<String> {
    let h = handle.trim().trim_start_matches("https://www.youtube.com/").trim_start_matches('@');
    let page = get(&format!("https://www.youtube.com/@{h}"))?;
    for key in ["\"channelId\":\"", "\"externalId\":\"", "channel_id="] {
        if let Some(i) = page.find(key) {
            let id: String = page[i + key.len()..].chars().take_while(|c| c.is_ascii_alphanumeric() || *c == '_' || *c == '-').collect();
            if id.starts_with("UC") {
                return Ok(id);
            }
        }
    }
    bail!("no channel id on youtube.com/@{h}")
}

fn youtube(target: &str, label: &str) -> Result<Vec<Item>> {
    let t = target.trim();
    let text = match fixture(&format!("youtube-{t}.xml")) {
        Some(x) => x,
        None => {
            let id = if t.starts_with("UC") { t.to_owned() } else { youtube_channel_id(t)? };
            get(&format!("https://www.youtube.com/feeds/videos.xml?channel_id={id}"))?
        }
    };
    let mut items = parse_feed(&text, label, "youtube");
    for i in &mut items {
        if let Some(id) = crate::media::youtube_id(&i.url) {
            if i.image.is_empty() {
                i.image = format!("https://i.ytimg.com/vi/{id}/mqdefault.jpg");
            }
        }
    }
    Ok(items)
}

fn rss(url: &str, label: &str, kind: &str) -> Result<Vec<Item>> {
    let text = match fixture(&format!("{kind}-{url}.xml")) {
        Some(x) => x,
        None => get(url)?,
    };
    Ok(parse_feed(&text, label, kind))
}

fn github(repo: &str) -> Result<Vec<Item>> {
    let r = repo.trim().trim_start_matches("https://github.com/").trim_end_matches('/');
    let text = match fixture(&format!("github-{r}.xml")) {
        Some(x) => x,
        None => get(&format!("https://github.com/{r}/releases.atom"))?,
    };
    let mut items = parse_feed(&text, r, "github");
    for i in &mut items {
        i.title = format!("{r} {}", i.title);
    }
    Ok(items)
}

/// RSS 2.0 or Atom: items or entries.
pub fn parse_feed(text: &str, label: &str, kind: &str) -> Vec<Item> {
    let Ok(doc) = roxmltree::Document::parse(text) else { return vec![] };
    let root = doc.root_element();
    let feed_title = root
        .descendants()
        .find(|n| n.has_tag_name("title"))
        .and_then(|n| n.text())
        .map(|t| t.trim().to_owned())
        .unwrap_or_default();
    let name = if label.is_empty() { feed_title } else { label.to_owned() };
    let mut out = vec![];
    for n in root.descendants().filter(|n| n.is_element() && (n.tag_name().name() == "item" || n.tag_name().name() == "entry")) {
        let child = |tag: &str| n.children().find(|c| c.is_element() && c.tag_name().name() == tag);
        let text_of = |tag: &str| child(tag).and_then(|c| c.text()).map(|t| t.trim().to_owned()).unwrap_or_default();
        let title = text_of("title");
        let link = child("link")
            .and_then(|l| l.attribute("href").map(str::to_owned).or_else(|| l.text().map(|t| t.trim().to_owned())))
            .unwrap_or_default();
        if title.is_empty() || link.is_empty() {
            continue;
        }
        let body = [text_of("description"), text_of("summary"), text_of("content")]
            .into_iter()
            .find(|s| !s.is_empty())
            .or_else(|| n.descendants().find(|d| d.tag_name().name() == "description").and_then(|d| d.text()).map(str::to_owned))
            .unwrap_or_default();
        let image = n
            .descendants()
            .find(|d| (d.tag_name().name() == "thumbnail" || d.tag_name().name() == "content") && d.attribute("url").is_some_and(|u| u.starts_with("http")))
            .and_then(|d| d.attribute("url"))
            .or_else(|| child("enclosure").filter(|e| e.attribute("type").is_some_and(|t| t.starts_with("image/"))).and_then(|e| e.attribute("url")))
            .map(str::to_owned)
            .or_else(|| first_img(&body))
            .unwrap_or_default();
        let date = [text_of("pubDate"), text_of("published"), text_of("updated"), text_of("date")].into_iter().find(|s| !s.is_empty()).unwrap_or_default();
        out.push(Item {
            url: link,
            title: strip_tags(&title),
            source: Source { kind: kind.into(), name: name.clone() },
            snippet: cut(&body, 300),
            image,
            meta: String::new(),
            published: parse_date(&date),
            discussion: String::new(),
        });
    }
    out
}

fn first_img(html: &str) -> Option<String> {
    let i = html.find("<img")?;
    let rest = &html[i..];
    let j = rest.find("src=\"")? + 5;
    let src: String = rest[j..].chars().take_while(|c| *c != '"').collect();
    src.starts_with("http").then(|| unescape(&src))
}

/// RFC 3339 (Atom) or RFC 2822 (RSS) to unix seconds; 0 when unreadable.
pub fn parse_date(s: &str) -> i64 {
    let s = s.trim();
    if s.is_empty() {
        return 0;
    }
    // A day alone: 2026-12-03 (a page's date, the scout's answer).
    if s.len() == 10 && s.as_bytes().get(4) == Some(&b'-') && s.as_bytes().get(7) == Some(&b'-') {
        let n = |a: usize, b: usize| s.get(a..b).and_then(|x| x.parse::<i64>().ok());
        if let (Some(y), Some(mo), Some(d)) = (n(0, 4), n(5, 7), n(8, 10)) {
            return days(y, mo, d) * 86_400 + 12 * 3600;
        }
        return 0;
    }
    // RFC 3339: 2026-12-03T08:10:00Z / +01:00
    if s.len() >= 19 && s.as_bytes().get(4) == Some(&b'-') {
        let n = |a: usize, b: usize| s.get(a..b).and_then(|x| x.parse::<i64>().ok());
        if let (Some(y), Some(mo), Some(d), Some(h), Some(mi), Some(se)) = (n(0, 4), n(5, 7), n(8, 10), n(11, 13), n(14, 16), n(17, 19)) {
            let mut t = days(y, mo, d) * 86_400 + h * 3600 + mi * 60 + se;
            let tail = &s[19..];
            let tail = tail.trim_start_matches(|c: char| c == '.' || c.is_ascii_digit());
            if let Some(sign) = tail.chars().next().filter(|c| *c == '+' || *c == '-') {
                let hh = tail.get(1..3).and_then(|x| x.parse::<i64>().ok()).unwrap_or(0);
                let mm = tail.get(4..6).and_then(|x| x.parse::<i64>().ok()).unwrap_or(0);
                let off = hh * 3600 + mm * 60;
                t -= if sign == '+' { off } else { -off };
            }
            return t;
        }
    }
    // RFC 2822: Tue, 03 Dec 2026 08:10:00 +0000
    let parts: Vec<&str> = s.split_whitespace().collect();
    let p = if parts.first().is_some_and(|w| w.ends_with(',')) { &parts[1..] } else { &parts[..] };
    if p.len() >= 4 {
        let months = ["jan", "feb", "mar", "apr", "may", "jun", "jul", "aug", "sep", "oct", "nov", "dec"];
        let mo = months.iter().position(|m| p[1].to_lowercase().starts_with(m)).map(|i| i as i64 + 1);
        let (d, y) = (p[0].parse::<i64>().ok(), p[2].parse::<i64>().ok());
        let hms: Vec<i64> = p[3].split(':').filter_map(|x| x.parse().ok()).collect();
        if let (Some(d), Some(mo), Some(y)) = (d, mo, y) {
            let mut t = days(y, mo, d) * 86_400 + hms.first().unwrap_or(&0) * 3600 + hms.get(1).unwrap_or(&0) * 60 + hms.get(2).unwrap_or(&0);
            if let Some(z) = p.get(4).filter(|z| z.len() == 5) {
                let sign = if z.starts_with('-') { -1 } else { 1 };
                let hh = z[1..3].parse::<i64>().unwrap_or(0);
                let mm = z[3..5].parse::<i64>().unwrap_or(0);
                t -= sign * (hh * 3600 + mm * 60);
            }
            return t;
        }
    }
    0
}

/// Days since 1970-01-01 of a civil date.
fn days(y: i64, m: i64, d: i64) -> i64 {
    let y = if m <= 2 { y - 1 } else { y };
    let era = if y >= 0 { y } else { y - 399 } / 400;
    let yoe = y - era * 400;
    let doy = (153 * (m + if m > 2 { -3 } else { 9 }) + 2) / 5 + d - 1;
    let doe = yoe * 365 + yoe / 4 - yoe / 100 + doy;
    era * 146_097 + doe - 719_468
}

/// A page's published date (unix seconds, 0 when it says none), for items whose source
/// gave none (web searches): `article:published_time`, `datePublished` (JSON-LD and
/// microdata, YouTube's too), `<time datetime>`.
pub fn page_date(url: &str) -> i64 {
    if !url.starts_with("http") {
        return 0;
    }
    if let Some(f) = fixture(&format!("page-{url}")) {
        return date_in(&f);
    }
    if std::env::var_os("COPPER_FEED_FIXTURES").is_some() {
        return 0;
    }
    get(url).map(|h| date_in(&h)).unwrap_or(0)
}

/// The published date a page's HTML states.
pub fn date_in(html: &str) -> i64 {
    let head = &html[..html.floor_char_boundary(html.len().min(400_000))];
    let value_after = |at: usize| -> Option<String> {
        // `content="…"` in the same tag, or `"key": "…"` in JSON.
        let end = head[at..].find(['>', '\n']).map(|e| at + e).unwrap_or(head.len());
        let tag = &head[head[..at].rfind('<').filter(|s| at - s < 300).unwrap_or(at)..end];
        if let Some(c) = tag.find("content=").or_else(|| tag.find("datetime=")) {
            let rest = &tag[c..];
            let rest = &rest[rest.find('=')? + 1..];
            let q = rest.chars().next()?;
            return Some(rest[1..].chars().take_while(|ch| *ch != q).collect());
        }
        let rest = &head[at..end.min(at + 200)];
        let colon = rest.find(':')?;
        let v = rest[colon + 1..].trim_start().strip_prefix('"')?;
        Some(v.chars().take_while(|c| *c != '"').collect())
    };
    for key in ["article:published_time", "og:published_time", "\"datePublished\"", "itemprop=\"datePublished\"", "\"uploadDate\"", "itemprop=\"uploadDate\"", "name=\"date\"", "name=\"pubdate\"", "<time datetime="] {
        let mut from = 0;
        while let Some(i) = head[from..].find(key) {
            let at = from + i;
            if let Some(v) = value_after(at) {
                let t = parse_date(&v);
                if t > 0 {
                    return t;
                }
            }
            from = at + key.len();
        }
    }
    0
}

/// A page's picture (og:image or twitter:image), for cards whose source gave none.
pub fn page_image(url: &str) -> Option<String> {
    if std::env::var_os("COPPER_FEED_FIXTURES").is_some() {
        return None;
    }
    let html = get(url).ok()?;
    let head = &html[..html.len().min(200_000)];
    for key in ["og:image", "twitter:image"] {
        let mut from = 0;
        while let Some(i) = head[from..].find(key) {
            let at = from + i;
            let start = head[..at].rfind('<').unwrap_or(at);
            let end = head[at..].find('>').map(|e| at + e).unwrap_or(head.len());
            let tag = &head[start..end];
            if let Some(c) = tag.find("content=") {
                let rest = &tag[c + 8..];
                let q = rest.chars().next()?;
                let v: String = rest[1..].chars().take_while(|ch| *ch != q).collect();
                if v.starts_with("http") {
                    return Some(unescape(&v));
                }
            }
            from = end;
        }
    }
    None
}

/// Download a card's picture into the cache: its path, or `None`.
pub fn cache_image(url: &str) -> Option<std::path::PathBuf> {
    // Tests: local pictures, no network.
    if let (Some(path), Some(_)) = (url.strip_prefix("file://"), std::env::var_os("COPPER_FEED_FIXTURES")) {
        return std::path::Path::new(path).is_file().then(|| std::path::PathBuf::from(path));
    }
    if !url.starts_with("http") {
        return None;
    }
    let dir = super::image_dir();
    let _ = std::fs::create_dir_all(&dir);
    use std::hash::{Hash, Hasher};
    let mut h = std::collections::hash_map::DefaultHasher::new();
    url.hash(&mut h);
    let path = dir.join(format!("{:016x}.img", h.finish()));
    if path.is_file() {
        return Some(path);
    }
    let tmp = path.with_extension("part");
    let ok = Command::new("curl")
        .args(["-fsSL", "--max-time", "20", "--max-filesize", "8000000", "-A", UA, "-o"])
        .arg(&tmp)
        .arg(url)
        .status()
        .is_ok_and(|s| s.success());
    if !ok {
        let _ = std::fs::remove_file(&tmp);
        return None;
    }
    // Stored as PNG or JPEG for the UI; anything the image crate reads is converted.
    let bytes = std::fs::read(&tmp).ok()?;
    let _ = std::fs::remove_file(&tmp);
    let img = image::load_from_memory(&bytes).ok()?;
    let img = img.thumbnail(640, 640);
    let out = path.with_extension("jpg");
    img.to_rgb8().save(&out).ok()?;
    std::fs::rename(&out, &path).ok()?;
    Some(path)
}

#[cfg(test)]
mod tests {
    use super::*;

    #[test]
    fn reads_hn() {
        let j = r#"{"hits":[{"objectID":"42","title":"Show HN: GPU text","url":"https://ex.com/a","points":412,"num_comments":188,"created_at_i":1764750000},
                    {"objectID":"43","title":"Ask HN: why?","url":null,"points":3,"num_comments":1}]}"#;
        let v = parse_hn(j);
        assert_eq!(v.len(), 2);
        assert_eq!(v[0].url, "https://ex.com/a");
        assert_eq!(v[0].meta, "412 points · 188 comments");
        assert_eq!(v[1].url, "https://news.ycombinator.com/item?id=43");
    }

    #[test]
    fn reads_reddit() {
        let j = r#"{"data":{"children":[
          {"data":{"title":"Layer rules &amp; blocks","permalink":"/r/hyprland/comments/1/x/","url":"https://www.reddit.com/r/hyprland/comments/1/x/","is_self":true,"ups":96,"num_comments":41,"subreddit_name_prefixed":"r/hyprland","selftext":"What changed?","created_utc":1764750000.0,
                   "preview":{"images":[{"source":{"url":"https://i.redd.it/a.jpg?w=1&amp;s=2"}}]}}},
          {"data":{"title":"Pinned","permalink":"/r/x/2","stickied":true}}]}}"#;
        let v = parse_reddit(j);
        assert_eq!(v.len(), 1);
        assert_eq!(v[0].title, "Layer rules & blocks");
        assert_eq!(v[0].url, "https://www.reddit.com/r/hyprland/comments/1/x/");
        assert_eq!(v[0].image, "https://i.redd.it/a.jpg?w=1&s=2");
        assert_eq!(v[0].source.name, "r/hyprland");
    }

    #[test]
    fn reads_rss_and_atom() {
        let rss = r#"<rss><channel><title>Simon's blog</title><item><title>Notes on LLMs</title><link>https://ex.com/n</link>
            <description>&lt;p&gt;Hello &lt;img src="https://ex.com/i.png"&gt; world&lt;/p&gt;</description><pubDate>Tue, 02 Dec 2026 10:00:00 +0000</pubDate></item></channel></rss>"#;
        let v = parse_feed(rss, "", "rss");
        assert_eq!(v.len(), 1);
        assert_eq!(v[0].source.name, "Simon's blog");
        assert_eq!(v[0].snippet, "Hello world");
        assert_eq!(v[0].image, "https://ex.com/i.png");
        assert_eq!(v[0].published, 1_796_205_600);
        let atom = r#"<feed xmlns="http://www.w3.org/2005/Atom" xmlns:media="http://search.yahoo.com/mrss/"><title>Chan</title>
            <entry><title>Video</title><link rel="alternate" href="https://www.youtube.com/watch?v=dQw4w9WgXcQ"/><published>2026-12-02T10:00:00+00:00</published>
            <media:group><media:thumbnail url="https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg"/></media:group></entry></feed>"#;
        let v = parse_feed(atom, "Alpine Lines", "youtube");
        assert_eq!(v[0].url, "https://www.youtube.com/watch?v=dQw4w9WgXcQ");
        assert_eq!(v[0].image, "https://i.ytimg.com/vi/dQw4w9WgXcQ/hqdefault.jpg");
        assert_eq!(v[0].source.name, "Alpine Lines");
        assert_eq!(v[0].published, 1_796_205_600);
    }

    #[test]
    fn page_dates() {
        assert_eq!(parse_date("1970-01-02"), 86_400 + 12 * 3600);
        let og = r#"<meta property="article:published_time" content="2026-06-10T08:00:00Z">"#;
        assert_eq!(date_in(og), parse_date("2026-06-10T08:00:00Z"));
        let ld = r#"<script type="application/ld+json">{"@type":"NewsArticle","datePublished": "2026-04-03T10:00:00+02:00"}</script>"#;
        assert_eq!(date_in(ld), parse_date("2026-04-03T08:00:00Z"));
        let yt = r#"<meta itemprop="datePublished" content="2026-11-30">"#;
        assert_eq!(date_in(yt), days(2026, 11, 30) * 86_400 + 12 * 3600);
        let t = r#"<p>Posted <time datetime="2025-12-24T07:00:00Z">Dec 24</time></p>"#;
        assert_eq!(date_in(t), parse_date("2025-12-24T07:00:00Z"));
        assert_eq!(date_in("<html><p>no date here</p></html>"), 0);
    }

    #[test]
    fn dates() {
        assert_eq!(parse_date("1970-01-02T00:00:00Z"), 86_400);
        assert_eq!(parse_date("1970-01-02T01:00:00+01:00"), 86_400);
        assert_eq!(parse_date("Fri, 02 Jan 1970 00:00:00 GMT"), 86_400);
        assert_eq!(parse_date("nonsense"), 0);
    }
}

/// The real sources, read only (`cargo test -p copper live_sources -- --ignored --nocapture`).
#[cfg(test)]
mod live {
    use super::*;

    #[test]
    #[ignore]
    fn live_sources() {
        for (kind, target) in [
            ("hn", "rust"),
            ("hn", ""),
            ("reddit", "r/hyprland"),
            ("youtube", "@NoBoilerplate"),
            ("rss", "https://simonwillison.net/atom/everything/"),
            ("github", "hyprwm/Hyprland"),
        ] {
            let spec = SourceSpec { kind: kind.into(), target: target.into(), label: String::new() };
            match collect(&spec) {
                Ok(v) => {
                    let first = v.first().map(|i| format!("{} | {} | img:{} | {}", i.title, i.url, !i.image.is_empty(), i.meta)).unwrap_or_default();
                    println!("{kind} {target}: {} items · {first}", v.len());
                }
                Err(e) => println!("{kind} {target}: ERROR {e:#}"),
            }
        }
        println!("og:image of a page: {:?}", page_image("https://simonwillison.net/"));
    }
}
