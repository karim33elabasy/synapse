# Specification Quality Checklist: Visit, Invoice and Collection

**Purpose**: Validate specification completeness and quality before proceeding to planning
**Created**: 2026-11-13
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
- [x] Scope is clearly bounded (cash day 006, approvals 007, doctor shares 015, insurance 016, plans 017, VAT out)
- [x] Dependencies and assumptions identified

## Feature Readiness

- [x] All functional requirements have clear acceptance criteria
- [x] User scenarios cover primary flows (record and collect, fee due moment, discount, balance and deposit, reversal, slip, diagnoses, To review)
- [x] Feature meets measurable outcomes defined in Success Criteria
- [x] No implementation details leak into specification

## Notes

- Defaults taken instead of questions: fee due "when the visit is recorded" unless the owner picks "on arrival";
  receptionist discount limit 10%; reception may void unpaid invoices, refunds Owner only until granted; above-limit discounts refused (approvals
  in 007); payments not tied to a cash day until 006. `/speckit-clarify` can revisit any of these.
