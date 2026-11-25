# Specification Quality Checklist: From the Ad to the Cash Drawer

**Purpose**: Validate specification completeness and quality before proceeding to planning
**Created**: 2026-11-25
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

- Validation run 1 (2026-11-25): three wording fixes made in the spec (FR-013 "a few times an hour" made measurable as
  4 an hour; "in batches" removed from FR-035; a repository file path removed from FR-044). Run 2: all items pass
  except the open markers below.
- **Open (2 markers, both privacy decisions for the owner, listed in "Owner decisions and actions" A2 and A3):**
  - FR-031: whether clinics in Saudi Arabia and the Gulf send outcomes to Meta by default, only after the owner turns it
    on, or only for people with a recorded permission.
  - FR-033: whether outcomes are sent only for people who came from a Meta ad, or for every paying patient.
  Each has a recommended answer in the owner's list; answer them with `/speckit.clarify` (or directly) before
  `/speckit.plan`.
- Meta names (ad account, ad set, campaign, dataset, Conversions API, system user, test event code) are the business
  objects the owner and Sherif use in Meta's own screens, not implementation choices. Facts about Meta in "Sources"
  are marked to be confirmed in `research.md` during planning.
- Default decisions the owner should confirm are listed in the spec's last section (A1, A4–A14), with owner actions
  B1–B6; none of them blocks building and testing with the recorded sample account.
