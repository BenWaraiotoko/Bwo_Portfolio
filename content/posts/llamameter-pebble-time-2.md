---
title: "LlamaMeter: I Shipped a Watch App for a Watch That Died in 2016"
date: 2026-12-23
publish: true
category: posts
tags:
  - pebble
  - ollama
  - smartwatch
  - c
  - watchapp
description: Ollama Cloud quotas on the wrist of a Pebble Time 2 — the watch Pebble cancelled in 2016 and builds again today. There's an app now.
---

In 2016, Pebble ran out of money. Fitbit bought what was left, the refunds went out, and the internet wrote eulogies for the record-breaking Kickstarter smartwatch.

So naturally, in December 2026, I just published a watch app for it.

It's called [LlamaMeter](https://apps.repebble.com/248f33cb90f4f71a779c849), it runs on the Pebble Time 2, and it shows my Ollama Cloud usage: quotas, credits, requests per day, and which models are eating them. If you own both a Time 2 and an Ollama account, statistically we already know each other. Stick around anyway — the *how* is the fun part.

## The problem it solves

Most of my inference runs somewhere with a limit: the thermal envelope of the Mac mini that [runs my local models](/posts/running-11-ai-models-locally-on-a-mac-mini), or the quotas on my Ollama Cloud plan. Ollama's limits are the sneaky kind — a session limit, a weekly limit, or credits if that's how your plan works, each resetting on its own schedule, not yours. That information lives on a web page behind a login. The right place for a billing dashboard; the wrong place for "how much runway do I have left?"

I'd already built LlamaMeter for iOS. But checking it means picking up the phone. A watch is better. A watch whose battery lasts *days* is better still.

## What's on the wrist

Three screens, on Up and Down. Select refreshes, and opening the app does too.

- **Quotas.** Session and weekly limits, with the time they reset — or your included credits and any purchased ones, if your plan uses credits. A quota whose reset time has passed shows a dash instead of a stale number, which is more honesty than most dashboards ever manage.
- **Requests.** Per day, over the last week. Days are UTC days, because that's what the API counts; "7 days" is the last seven plus today, and today is drawn darker because it isn't finished yet.
- **Models.** Share of each model over 7 and 30 days. Past five models, the least-used ones fold into "Others" — a 200-pixel screen has opinions about your data visualization.

| Quotas | Requests | Models |
|--------|----------|--------|
| ![Quotas screen](/images/posts/llamameter-pebble-time-2/quotas.webp) | ![Requests per day](/images/posts/llamameter-pebble-time-2/requetes.webp) | ![Model share](/images/posts/llamameter-pebble-time-2/modeles.webp) |

Offline, the last reading stays on screen with its timestamp — the watch tells you what it last knew, and when. The app is in English or French, following the watch or the phone, with a setting to force one.

## How Pebble apps work (the fun part)

Every Pebble app is two programs. The watch runs C. The phone runs JavaScript, inside the Pebble app itself, and the phone is the one that talks to the network — the watch never makes an HTTP request in its life.

In LlamaMeter, the phone side does two GETs to ollama.com — `/api/balance`, then `/api/usage` — packs the answer into a small payload, and the C on the watch draws it. Refreshes are capped at one per 12 seconds, because a wrist button that can hammer a metered API deserves a speed limit.

`package.json` declares network access to `ollama.com` and nothing else. No ads, no tracking, no server on my side — there is nothing to send your data to.

## About your API key

The key lives on your phone, in the Pebble app's settings. Full disclosure: that is not the iOS keychain, it's the app's own settings storage. So do what I did — create a key *just for the watch* (Settings → Keys on ollama.com), paste only that one, and revoking it is a single click if you ever feel like it. The key is never sent to the watch and never shown again in the settings page.

## How this is even possible

Pebble died; its owners didn't. The Rebble Alliance kept the watches and the services running after the shutdown. In 2025 Google open-sourced PebbleOS — and then came the plot twist nobody writes into product roadmaps: Pebble is a company again, and it sells brand-new watches.

The watch it chose to rebuild is, of course, the Time 2 — the 2016 Kickstarter that was cancelled before a single unit shipped. A decade late: 1.5-inch color e-paper display, $225, and over 40,000 already shipped. That's why I wrote this app for the Time 2 and not for whatever's rarest on eBay — it's a watch Pebble actually builds and sells today, brand new, [on its site](https://repebble.com/watch), and that people can install things on.

Around the comeback, the machinery survived remarkably well: a rebuilt phone app, a working app store, and CloudPebble — the in-browser IDE — still very much alive. My app's store page has a "Remix on CloudPebble" button; the entire toolchain for this platform runs in a browser tab.

The listing is "Unlisted" — reachable by its link, absent from search. Which means this article is the distribution network. Hi.

## Try it

1. Open [the store page](https://apps.repebble.com/248f33cb90f4f71a779c849) on the phone that runs the Pebble app, and add the app. You need a Pebble Time 2.
2. Accept the access to `ollama.com` if the app asks. Without it you get "Offline", which is at least honest.
3. Create a key on ollama.com → Settings → Keys, paste it in LlamaMeter's settings, done.

It's free and open source under MIT. Tested on iOS; Android not yet — and that's the one report I can't write myself. If you have an Android phone and a Pebble Time 2, congratulations on the rare combo, and please tell me how it goes: I'm actively collecting those reports, works-great feedback and bug reports alike. Issues are welcome on [GitHub](https://github.com/BenWaraiotoko/llamameter-pebble), in English or in French.

LlamaMeter is an independent project — not affiliated with, endorsed by, or sponsored by Ollama. In this particular case the disclaimer is also a factual description of the infrastructure: there isn't any.

A platform never really dies while its toolchain still runs and somebody still builds for it — and Pebble went one better and started building watches again. An e-ink watch showing me how much LLM I've got left, on a battery that outlasts my phone: that's the future, taking the scenic route.

If you've got a Time 2, try it. If you don't, they're $225 and last for days. Pretty neat, right?
