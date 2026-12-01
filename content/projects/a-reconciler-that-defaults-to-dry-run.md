---
title: "My Inventory Tool Has Never Written a Single Object"
date: 2026-12-01
publish: true
category: project
tags: [python, netbox, automation, idempotency]
description: "Months of connectors, guard rails and dry-runs. Zero writes. On purpose."
aliases:
  - /projects/a-reconciler-that-defaults-to-dry-run
---

I built a tool whose main job is to write to the source of truth. It has never written a single object.

That's not a bug. That's the current milestone.

## What It Is

A Python CLI that pulls asset data from every system that claims to know what's in the datacenter, reconciles it, and is built to push the result into NetBox.

The connectors: a DCIM, a network scanner, the hypervisor, an internal CMDB, an endpoint agent, CDP/LLDP collected live over SSH from the switches, two firewall APIs, storage arrays, cabling drawings, patch-panel exports. Fifteen source packages, each with a `client.py` for the raw API and an `importer.py` that returns the same canonical `Asset` model.

About 53,000 lines of Python, 155 test files, 245 commits, around 55 CLI commands. Python 3.12, `uv`, Click, Pydantic, `pynetbox`, `pyvmomi`, `netmiko`, `rapidfuzz`, Streamlit. CI gates on `ruff`, `mypy` and `pytest` with a 70% coverage floor.

## Where It Stands

The project is paused before its first production run. What I do instead is push the connectors further — more fields, more sources, more automation — to find the ceiling.

I still haven't run a single `--apply`. Not because the write code is missing. Because I don't trust my connectors yet, and every dry-run keeps proving me right.

Take one recent run. About 400 devices would have been created or patched.

A CMDB import silently dropped my filter on a field it didn't recognize, so half the records came back as "everything". A serial number field held a SKU — a valid string, wrong column, accepted without a word. A scanner was still reporting IPs for machines that had moved months ago, and would have re-created them as new assets.

Nothing in that run raised an error. Exit code 0, clean logs, plausible payloads, green across the board.

Every one of them would have been a bad write into the system everyone else trusts.

A wrong serial number doesn't break anything. It just makes every future decision wrong, quietly, forever.

## Writing Is Opt-In, Twice

Every write path is dry-run by default. To actually write, you pass `--apply`, then confirm a prompt — or `--yes` for automation. No flag, no write.

The scheduled pipeline goes further: a step writes only if the manifest says `apply: true` *and* the command line says `--apply --yes`. Either one missing, the whole run is a preview. The docs call it double detonation, because that's what it is.

Write steps can also carry a cap. A preflight dry-run counts what *would* be created; above the cap, the step is marked `capped` and the real run never starts. If a connector suddenly returns garbage, I'd rather find a capped step than hundreds of new devices.

## Idempotency by Hash

Every object the tool would write carries a SHA-256 content hash in a custom field. It covers the identity anchors (serial, MACs, IPs, hostname), the pushed platform and primary IP, the last-seen date, and a hardware fingerprint.

Matching hash, skipped write. A run that finds nothing new should make zero API writes.

The rule that matters: create and update must hash *exactly* the same fields. Otherwise every freshly created object gets re-patched on the next run — the kind of bug that breaks nothing, so you only spot it in the API logs. It's written down now, before it gets the chance to happen.

## Never Delete

The tool marks things. It doesn't remove them.

A VM that vanishes from the hypervisor goes to `decommissioning` — reversible, capped at 25 per run, and only for VMs the tool tagged itself. Cables are never deleted: a vanished neighbor keeps its cable until a human pulls it. Bulk imports write a rollback CSV *before* any change, and re-importing it puts you back where you started.

## The Lesson

Two things I'd do first, next time. Define the precedence rules on day one — which source wins for which field turned out to be the heart of the project, and I discovered it one connector at a time. And mark stale data from the very first import: most of the trust problems came from old records that looked exactly like fresh ones.

Dry-run isn't a step before the real thing. For now, it *is* the real thing — it's how the connectors earn trust.

A tool that writes to the source of truth should be scared of itself. Mine is. I'll flip `--apply` when the dry-runs stop surprising me.
