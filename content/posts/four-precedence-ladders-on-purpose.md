---
title: "Four Precedence Ladders, on Purpose"
date: 2026-12-30
publish: true
category: posts
tags: [netbox, source-of-truth, data-quality, architecture, opinion]
description: "One global ranking of sources looks clean. It would quietly break three things."
---

The DCIM said one of our servers was running "Webserver".

Not Windows. Not Linux. "Webserver". Others were running "Router" and "Network device". That's when I realized "which source wins?" doesn't have one answer.

## The Setup

[Last time I wrote about matching records](/posts/reconciliation-was-supposed-to-be-easy) that describe the same machine. This is what happens right after.

The tool merges asset data from a DCIM (NetBox), a network scanner, the hypervisor, a CMDB, an endpoint agent, switch CDP/LLDP dumps and cabling drawings. Once two records are matched as the same machine, you hit the real question: they disagree. Which one do you believe?

The obvious answer is a single global ranking. One list, one truth, clean code.

It's also wrong. There are four rankings in the tool today. It looks like duplication, and it's tempting to merge them. Here's why I won't.

## Ladder 1: What Do We Show?

When merged data is displayed, the curated DCIM wins:

```text
NETBOX > SCANNER > HYPERVISOR > CMDB > CDP > CABLING
```

A human typed that rack position on purpose. A scan should never silently overwrite it in the merged view. If they disagree, the divergence goes into a review export, and a person decides.

Two rules on top. Fresh always beats stale, whatever the rank. And an *empty* DCIM field falls through to the scans — curated doesn't mean "curated blank".

## Ladder 2: What's Plugged Into What?

For topology, the order flips. Live network first.

A CDP neighbor seen this morning beats a cabling drawing from years ago. The drawing is what someone *planned*. The switch is what's actually there. Use Ladder 1 here and the documentation wins against reality — which is precisely the bug the tool exists to fix.

## Ladder 3: What Do We Write?

Writing back to the DCIM gets its own policy. A fresh scan drives the OS and the IPs. Rack, unit and model stay with the DCIM.

This one isn't about display. Get it wrong and the source of truth itself changes. It's a per-field decision about who may change what in the source of truth, and it lives right next to the write code, where it'll actually be read.

## Ladder 4: What OS Is This, Really?

Back to "Webserver".

At some point, a sync had copied the scanner's platform field into the DCIM. Except when the scanner doesn't know a machine's OS, it falls back to its *asset type*. So the curated source ended up with operating systems named after job descriptions.

The fix was to treat the OS as a *measurement*, not an attribute. The ladder ranks how directly each source measured it: a first-hand agentless collector, then the endpoint agent, then the scanner, then the hypervisor's guest OS, then the switch's `show version`, and the DCIM platform field dead last. Stale sources go to the bottom. On top of that, an explicit `NOT_AN_OS` list filters out the asset types that leaked in.

The DCIM is first in Ladder 1 and last in Ladder 4. Both are correct.

## Why Not Unify?

Because each ladder answers a different question:

| Ladder | Question | Who wins |
|---|---|---|
| Read merge | What do we show? | Curated first |
| Topology | What's plugged in? | Live first |
| Write policy | What may we change? | Per field |
| OS | What runs on it? | Closest measurement |

Merge them and one of these questions gets the wrong answer. Silently. Usually the one you weren't looking at when you "cleaned up" the code.

So the project docs say it in bold: *do not unify them*. Half of that sentence is for the AI coding agents I work with, which love a good refactor. The other half is for future me.

## The Lesson

"Source of truth" is not a property of a system. It's a property of a system *for a given question*.

The DCIM is the truth about where a server sits. It's a terrible witness about what's running on it. Write down which question you're answering before you write the ranking.

*Duplication is cheaper than the wrong abstraction. Four short lists beat one clever one.*
