# Specification Quality Checklist: Rules, Flows, Existing-Patient Upselling and AI Conversation Scoring

**Purpose**: Validate specification completeness and quality before proceeding to planning
**Created**: 2026-11-24
**Feature**: [spec.md](../spec.md)

## Content Quality

- [x] No implementation details (languages, frameworks, APIs)
- [x] Focused on user value and business needs
- [x] Written for non-technical stakeholders
- [x] All mandatory sections completed

## Requirement Completeness

- [x] No [NEEDS CLARIFICATION] markers remain
- [x] Requirements are testable and unambiguous
- [x] Success criteria are measurable
- [x] Success criteria are technology-agnostic (no implementation details)
- [x] All acceptance scenarios are defined
- [x] Edge cases are identified
- [x] Scope is clearly bounded
- [x] Dependencies and assumptions identified

## Feature Readiness

- [x] All functional requirements have clear acceptance criteria
- [x] User scenarios cover primary flows
- [x] Feature meets measurable outcomes defined in Success Criteria
- [x] No implementation details leak into specification

## Notes

- The Sources and Assumptions sections name Meta, WhatsApp, Gemini and Supabase. They are the external services the
  owner chose, not design choices of this spec; the requirements themselves do not depend on them.
- One spec covers three stations (3, 4, 5), as the owner asked for few, large specs. Stories are ordered so that
  US1–US5 (P1) make a usable engine without the coach, presets or AI.
- **Decided (owner, 2026-11-24):** the ten questions first left open with defaults (quiet hours and weekly limits,
  spending cap and spend tracking, flow kind and priority, button replies vs "a reply stops it", test-mode side
  effects, the final temperature and its new display names, the AI service list, who may edit automation, "money
  after the flow" within 120 days, backfill on activation) are closed. The decisions are listed in spec.md
  "Decided" and written into the requirements, data model, contracts and tasks.
- Trials before anything depends on them (quickstart T1–T5): template status notices, the instant path, `pg_net`
  from the tick, Meta's limit error shapes, AI accuracy on real conversations.
