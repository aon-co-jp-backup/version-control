//! Holds: upgrades that were looked at and deliberately postponed, with a reason and a date to look again.
//! 保留: 調べたうえで見送る版上げ。理由と見直しの期限を `holds.toml` に書く。
//! Vulnerabilities, diverged or broken clones are never held.
use crate::report::RepoStatus;
use anyhow::{Context, Result};
use serde::Deserialize;
use std::path::Path;

#[derive(Debug, Deserialize, Clone)]
pub struct Hold {
    /// Repository folder name, or "*" for every repository.
    pub repo: String,
    /// Dependency name.
    pub name: String,
    /// Last day the hold applies (YYYY-MM-DD, UTC). After it the item is announced again.
    pub until: String,
    pub reason: String,
}

#[derive(Debug, Deserialize, Default)]
struct File {
    #[serde(default)]
    hold: Vec<Hold>,
}

/// A missing file means no holds; a broken one is an error (silently ignoring it would resume the noise or hide it).
pub fn load(path: &Path) -> Result<Vec<Hold>> {
    if !path.exists() {
        return Ok(Vec::new());
    }
    let text = std::fs::read_to_string(path).with_context(|| format!("cannot read {}", path.display()))?;
    let file: File = toml::from_str(&text).with_context(|| format!("invalid {}", path.display()))?;
    for h in &file.hold {
        anyhow::ensure!(is_date(&h.until), "{}: until must be YYYY-MM-DD, got {:?} ({} {})", path.display(), h.until, h.repo, h.name);
    }
    Ok(file.hold)
}

fn is_date(s: &str) -> bool {
    let b = s.as_bytes();
    b.len() == 10 && b.iter().enumerate().all(|(i, c)| if i == 4 || i == 7 { *c == b'-' } else { c.is_ascii_digit() })
}

/// `YYYY-MM-DD` (UTC) of a unix time.
pub fn date_of(unix: u64) -> String {
    // civil-from-days (Howard Hinnant's algorithm)
    let z = (unix / 86_400) as i64 + 719_468;
    let era = z / 146_097;
    let doe = z - era * 146_097;
    let yoe = (doe - doe / 1460 + doe / 36_524 - doe / 146_096) / 365;
    let doy = doe - (365 * yoe + yoe / 4 - yoe / 100);
    let mp = (5 * doy + 2) / 153;
    let d = doy - (153 * mp + 2) / 5 + 1;
    let m = if mp < 10 { mp + 3 } else { mp - 9 };
    format!("{:04}-{:02}-{:02}", yoe + era * 400 + i64::from(m <= 2), m, d)
}

/// Routes held upgrades to "held" (kept on the dashboard, never announced or auto-upgraded).
/// Returns one line per held item, with the reason.
pub fn apply(repos: &mut [RepoStatus], holds: &[Hold], today: &str) -> Vec<String> {
    let mut held = Vec::new();
    for r in repos {
        for i in r.items.iter_mut() {
            if i.route != "claude" || !["major", "minor", "patch"].contains(&i.gap.as_str()) {
                continue;
            }
            if let Some(h) = holds.iter().find(|h| (h.repo == "*" || h.repo == r.name) && h.name == i.name && today <= h.until.as_str()) {
                i.route = "held".into();
                held.push(format!("{} {} {} (until {}): {}", r.name, i.name, i.latest, h.until, h.reason));
            }
        }
    }
    held
}

#[cfg(test)]
mod tests {
    use super::*;
    use crate::report::Item;

    fn repo(gap: &str) -> RepoStatus {
        let item = Item { source: "crates.io".into(), name: "windows".into(), req: "0.62".into(), latest: "0.101.0".into(), gap: gap.into(), route: "claude".into(), file: "Cargo.toml".into() };
        RepoStatus { name: "ime".into(), items: vec![item], ..Default::default() }
    }

    #[test]
    fn dates() {
        assert_eq!(date_of(0), "1970-01-01");
        assert_eq!(date_of(951_782_400), "2000-02-29");
        assert_eq!(date_of(1_798_761_599), "2026-12-31");
    }

    #[test]
    fn holds_until_the_date_and_never_hides_vulnerabilities() {
        let h = vec![Hold { repo: "ime".into(), name: "windows".into(), until: "2027-03-01".into(), reason: "x".into() }];
        let mut r = [repo("major")];
        assert_eq!(apply(&mut r, &h, "2027-03-01").len(), 1);
        assert!(r[0].claude_items().is_empty());
        let mut r = [repo("major")];
        assert_eq!(apply(&mut r, &h, "2027-03-02").len(), 0);
        let mut r = [repo("vuln")];
        assert_eq!(apply(&mut r, &h, "2026-12-04").len(), 0);
    }

    #[test]
    fn bad_dates_are_rejected() {
        assert!(is_date("2027-03-01") && !is_date("2027-3-1") && !is_date("soon"));
    }
}
