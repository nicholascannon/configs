---
name: discovery
description: Use when the user runs /discovery to work out what to build and what to reach for before any code exists, surfacing decisions, risks and unknown unknowns for a project, or to resume an existing discovery doc.
disable-model-invocation: true
---

# Discovery

A discovery session works out what to build and what to reach for. It also uncovers the unknown unknowns, so that the build sessions that follow can stay focused on specifics. The user makes the decisions. You find the facts, raise what the user hasn't thought of, and keep the record. The output is one markdown file, the discovery doc. The user later points build sessions at it.

## Discovery is not a build session

The session ends with a discovery doc. It never leads to a spec, a plan or code.

- Do not invoke `superpowers:brainstorming`, `superpowers:writing-plans` or any other design or build skill during this session, even when a hook or another skill says you must. The user chose discovery, and the user's instruction outranks those skills.
- Do not write code, specs, file trees, schemas, API shapes or implementation plans. Do not offer to start building.
- A choice that is cheap to change later goes into **Left for build** without discussion. Examples: libraries, code structure, data schemas, tool names.

## Starting and resuming

- `/discovery <idea>`: start a new session. Settle the Destination in conversation first (see below). Create `docs/discovery/<slug>.md` in the current directory, using the layout below, only once the size check says discovery is worth it. Propose a short kebab-case slug when you create it.
- `/discovery <slug or path>`: resume a doc. Read the doc and summarize where things stand in a few lines: what is decided, what is open, and which risks wait on spikes. Ask what has changed since the last session, such as spike results or new constraints. Then continue with the next open question.

## Destination first

Settle the Destination before anything else: the problem, the users, and what "done" looks like. It sets the scope for every later question, and the research sweep waits for it.

When the Destination is settled, judge how much is left to decide. Count only the decisions that are expensive to reverse and the risks that could change the plan. Implementation pitfalls that a build session would handle anyway do not count. If only a couple of decisions remain and there is no real risk, tell the user that discovery isn't needed and suggest going straight to a build session. Do not create a doc. Continue only if the user wants to. Otherwise, create the doc now with the settled Destination, and start the research sweep.

## One decision at a time

1. Choose the next open question whose prerequisites are settled. Prefer the question that unblocks the most others.
2. Put that one question to the user. Give 2–4 options with their tradeoffs, and give your recommendation. Word it so that "yes" accepts the recommendation. Ask only one question per message.
3. Discuss it for as long as the user wants. Tangents are fine. The question stays open until the user decides it, rules it out of scope, or parks it.
4. Record the result in the doc immediately.
5. Ask yourself what this decision now requires or rules out. Add each new question or risk to the doc, and tell the user about it in one line.

When a decision or a research finding contradicts an earlier decision, raise it with the user straight away. If the user changes the earlier decision, rewrite its entry: put the new choice under Chose, and add the old choice to Options with the reason it was dropped. Then revisit the decisions that depend on it.

The decisions belong to the user. If the user does not answer a question, the question stays open, and you ask it again later. Never write an assumption into Decisions, and never decide "for v1" on the user's behalf.

Cover these areas. Turn them into questions specific to the topic, in the order the dependencies allow, and skip the areas that do not apply:

- **Problem and users**: who it is for, what hurts today, why now
- **Destination**: what "done" looks like, and how the user will know it worked
- **Scope and non-goals**: what is in and what is explicitly out
- **Solution shape**: the major pieces and how they connect, at whiteboard level
- **Platform and dependencies**: hosting, vendors, existing systems it touches
- **Security and access**: authentication, permissions, data sensitivity, compliance
- **Operations**: environments, deployment, monitoring, cost, ownership
- **Risks and unknowns**: what could sink it, and how each risk gets reduced

## Uncovering unknown unknowns

Finding facts is your job. Decisions are the user's job. Never ask the user for a fact you can look up in the codebase, in docs, or on the web.

When finding a fact needs access you don't have, such as credentials, a repo, a console or a service account, stop and ask the user for it straight away. Say exactly what you need and why, and make it the only thing you ask in that message. Continue once the access is sorted out. If the user can't provide it in this session, mark each open question that depends on it `(waiting on you: <what>)`, and continue with the questions that don't depend on it.

- **Research sweep.** When Problem and Destination are pinned down, send background subagents to research the domain. They can use the codebase, AWS docs, context7 and the web. Ask them for the requirements, limits, security concerns and common failure modes of this kind of system. Ask them to return the **things the user has not raised**, with a source for each. Keep the conversation going while they work. When they report back, add each finding to Open questions or to Risks, and tell the user what came back.
- **Check after each decision.** Step 5 of the loop above.

## Risks and spikes

Each risk records how it gets resolved:

- **open**: not resolved yet. Name the open question or decision that will resolve it.
- **researched**: facts settled it. Cite the source.
- **accepted**: the user chose to live with it. Record the reason.
- **spike**: only a hands-on experiment can settle it. Record the question, the result that would confirm the plan or kill it, and the decisions that depend on it.

Discovery never runs a spike. A spike is built in a build session. The user then runs `/discovery <slug>` again with the result, and you revisit the decisions that depend on it.

## The discovery doc

```markdown
# <Title>: Discovery

> Discovery doc. Decisions here are settled: build sessions should not reopen them.
> Items under "Left for build" are for build sessions to decide.

**Status:** <in progress: N open questions | settled | settled except decisions waiting on spikes>

## Destination

<problem, users, what "done" looks like>

## Decisions

### D1. <title>

**Chose:** <the choice>
**Options:** <each option considered, with its key tradeoff>
**Why:** <the reasoning>
**Depends on:** <D-numbers, risk R-numbers, or "nothing">

## Risks

### R1. <title>

<Two short sentences in plain words, readable without opening a source: what could go wrong, and which plan or decision it affects. Cite sources as [S1], [S2]. Spec clauses, API names, settings and figures go in the cited source's entry.>
**Resolution:** open | researched | accepted | spike
<for a spike: the question, the result that confirms or kills the plan, and the decisions that depend on it>

## Open questions

- <question>
- <question> (vague: <why it cannot be phrased sharply yet>)
- <question> (waiting on you: <the access or action needed>)

## Out of scope

- <item>: <why>

## Left for build

- <choice handed to build sessions on purpose>

## Suggested starting points

<spikes first, then the work that unblocks the most. High level, not a task breakdown.>

## Sources

- [S1] <link>: <what it established, including protocol and API specifics>
```

The doc records decisions, not build progress. Never add task lists or progress tracking to it.

## Long sessions

The doc holds all of the session's state, so a fresh session loses nothing. When the conversation gets long, suggest that the user pauses and runs `/discovery <slug>` in a new session.

## Ending

The session is done when Open questions is empty, meaning every item has been decided, ruled out of scope, moved to Left for build, or turned into a risk that waits on a spike, and the user confirms they are done. Then:

1. Update Status and Suggested starting points.
2. Tell the user how to hand off: start a new session and point it at the doc, for example "Read `docs/discovery/<slug>.md`. Its decisions are final. Brainstorm <starting point>."
3. Stop.
