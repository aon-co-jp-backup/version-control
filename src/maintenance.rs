//! Consolidate only unambiguous lower bounds. Raw findings stay in status.json.
use crate::report::{fingerprint, Item, RepoStatus};
use semver::Version;
use std::collections::BTreeMap;

fn lower_bound(i: &Item) -> Option<(&str, Version)> {
    if i.gap != "vuln" || i.source != "RustSec" {
        return None;
    }
    let (id, desc) = i.latest.split_once(" 修正: ")?;
    let req = desc.split_once(" — ")?.0;
    let v = Version::parse(req.strip_prefix(">=")?.trim()).ok()?;
    if !id.starts_with("RUSTSEC-") || !v.pre.is_empty() || !v.build.is_empty() {
        return None;
    }
    Some((id, v))
}

pub fn grouped(items: Vec<&Item>) -> Vec<Item> {
    let mut result = Vec::new();
    let mut groups = BTreeMap::new();
    for item in items {
        if let Some((id, bound)) = lower_bound(item) {
            let key = (&item.file, &item.name, &item.req, &item.route);
            let (idx, ids, highest) = groups.entry(key).or_insert_with(|| {
                let idx = result.len();
                result.push(item.clone());
                (idx, Vec::new(), bound.clone())
            });
            ids.push(id);
            if bound > *highest {
                *highest = bound
            }
            if ids.len() > 1 {
                ids.sort_unstable();
                ids.dedup();
                result[*idx].latest=format!("{} 修正: >={} — 同じ依存を一度更新し全件再検査 / update once and rescan all advisories",ids.join(","),highest);
            }
        } else {
            result.push(item.clone())
        }
    }
    result
}

// Count-only changes in clone lag must not page again for the same urgent item.
// Include findings beyond the display limit and all security IDs.
pub fn notification_key(repo: &RepoStatus, msg: &str) -> String {
    if !repo.urgent() {
        return fingerprint(msg);
    }
    let mut issues = repo
        .claude_items()
        .into_iter()
        .filter(|i| matches!(i.gap.as_str(), "vuln" | "diverged" | "error"))
        .map(|i| serde_json::to_string(i).expect("plain strings"))
        .collect::<Vec<_>>();
    issues.sort();
    fingerprint(&issues.join("\n"))
}

#[cfg(test)]
mod tests {
    use super::*;
    fn item(id: &str, req: &str) -> Item {
        Item {
            source: "RustSec".into(),
            name: "serde_json".into(),
            req: "1.0.154".into(),
            latest: format!("RUSTSEC-2026-{id} 修正: {req} — issue"),
            gap: "vuln".into(),
            route: "claude".into(),
            file: "rust/server/Cargo.lock".into(),
        }
    }
    #[test]
    fn three_alerts_one_change() {
        let rows = [
            item("0659", ">=1.0.156"),
            item("0650", ">=1.0.157"),
            item("0649", ">= 1.0.157"),
        ];
        let g = grouped(rows.iter().collect());
        assert_eq!(g.len(), 1);
        assert!(g[0].latest.contains(">=1.0.157"));
        for i in ["0649", "0650", "0659"] {
            assert!(g[0].latest.contains(i))
        }
    }
    #[test]
    fn separate_scopes_and_unresolved() {
        let a = item("0649", ">=1.0.157");
        let mut b = item("0650", ">=1.0.157");
        b.file = "Cargo.lock".into();
        let c = item("0659", ">=1.0.156 / ^2.0");
        let d = item("0660", "修正版なし");
        assert_eq!(grouped(vec![&a, &b, &c, &d]).len(), 4)
    }
    #[test]
    fn lag_changes_do_not_repeat_alerts() {
        let mut r = RepoStatus::default();
        r.items.push(item("0649", ">=1.0.157"));
        let first = notification_key(&r, "lag 1");
        let mut behind = item("0650", ">=1.0.157");
        behind.gap = "behind".into();
        r.items.push(behind);
        assert_eq!(first, notification_key(&r, "lag 2"));
        r.items.push(item("0659", ">=1.0.156"));
        assert_ne!(first, notification_key(&r, "lag 2"));
    }
}
