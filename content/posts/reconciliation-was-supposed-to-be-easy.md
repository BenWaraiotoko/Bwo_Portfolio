---
title: "Reconciliation Was Supposed to Be the Easy Part"
date: 2026-12-22
publish: true
category: posts
tags: [netbox, data-quality, inventory, python, correlation]
description: "Seven systems describe the same servers. None of them agree on what a server is."
---

How hard can it be to match a list of servers against another list of servers?

That was my actual question at the start. I had seven systems that all claimed to know what was in the racks: a DCIM (NetBox), an agentless network scanner, the hypervisor, a corporate CMDB, an endpoint agent, CDP/LLDP dumps from the switches, and cabling drawings. Same machines, different angles. Join on hostname, done by Friday.

Famous last words.

## The Setup

The plan was simple on paper. Every source gets a connector. Every connector returns the same Pydantic model — an `Asset` with a serial, some MACs, some IPs, a hostname, and the set of sources it came from. Then one engine merges the flat list into deduplicated assets, and the result gets pushed to NetBox.

```text
connectors → canonical Asset → CorrelationEngine.merge() → NetBox sync / topology viewers
```

Except the push had to wait. For a long time every run was a dry-run, because every dry-run taught me something new about my own connectors. That part [has its own story](/projects/a-reconciler-that-defaults-to-dry-run) — this one is about the matching itself.

## Stage 1: Hostnames Will Do

They won't.

The same box shows up as `srv-app01`, `SRV-APP01.corp.local`, `srv-app01.local`, and a production alias buried in a free-text description field. Normalizing means stripping domain suffixes. And here's the first trap: if you check `.local` before `.corp.local`, you strip half a suffix and corrupt the key.

The fix is one line — sort the suffixes by descending length before matching. It's now a rule in the project docs, because someone will "simplify" it one day.

## Stage 2: Fine, IPs Then

IPs feel solid. They're unique, they're in every source, they're easy to compare.

They're also reassigned. The scanner remembers assets it hasn't seen in weeks. A decommissioned server's IP gets handed to a new VM, and two unrelated machines merge into one Frankenstein asset with the old serial and the new OS.

So I stopped treating all data as equally true. Scanner assets older than 30 days — or with no `lastSeen` at all — get tagged `stale`. Stale assets:

- are never matched or indexed by IP,
- lose every field conflict against a fresh source,
- never trigger the creation of a new object downstream.

Serials and MACs still count. Those don't get reassigned. An IP is a lease. A serial is a birth certificate.

## Stage 3: Serials Are Sacred

Serials became the top anchor. Then the duplicate-serial audit lit up.

Same serial on several different servers. The real answer turned out to be very human: someone had typed the product SKU — the part number shared by every unit of that model — into the DCIM's *Serial* field. Every server of that model now "shared" a serial.

The SKU is now captured separately as enrichment, and it never takes part in matching. The audit shows both columns side by side, so whoever fixes it can see what was typed where.

Even the strongest anchor is only as good as the person who typed it.

## Stage 4: The Filter That Wasn't

The CMDB was the sneakiest one.

It's a group-wide instance, so the connector filters by a business-unit column. The query worked. It returned data. Lots of data. Way too much data.

The CMDB silently drops a condition on a column its schema doesn't know. No error. No warning. It returns the *whole* CMDB, and you think your filter worked because you got rows back.

The fix: before trusting the scope, compare the record count with and without the filter. If they're equal, the filter is a no-op, and the test command says so out loud.

An empty result is a bug you notice. A full result is a bug you ship.

## The Ladder

What came out of all this is a match priority, highest wins:

```text
serial → MAC → IP → hostname exact → hostname normalized → alias hostname → fuzzy (≥ 85%)
```

Fuzzy matching sits at the bottom on purpose. When a field conflict rests on a fuzzy match, the audit CSV says so in an anchor/confidence column. A human can then decide whether `srv-app01` and `srv-app10` are really the same machine. Usually not.

The read-only audits keep the backlog honest. One reconciliation pass flagged 170 discrepancies between sources. One IP-coverage audit listed 395 addresses to review against the IPAM. That's not a failure report. That's the to-do list I'd have written into NetBox if I'd trusted the first version.

## The Lesson

I thought reconciliation was a join. It's not. It's a trust problem dressed up as a join.

Every source is right about something and wrong about something else. The scanner is fresh but forgets nothing. The DCIM is curated but typed by humans. The CMDB answers confidently even when it ignored your question.

So before you match two records, decide how much you believe each one. And before you write the result, decide how much you believe your own code.
