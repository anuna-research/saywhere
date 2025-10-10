# Unified Specification‑Driven Development Guide
Component‑First, AI‑Assisted, Technology‑Agnostic

## Introduction: The Paradigm Shift
Specification‑Driven Development (SDD) inverts the traditional relationship between specifications and code. Specifications are the primary, executable artifacts that generate working systems; code is their expression. This shift is enabled by AI’s ability to understand and implement rigorous specifications while architectural discipline is maintained through constitutional principles.

This guide unifies proven practices from software architecture, requirements engineering, and AI‑assisted development into a coherent framework. It incorporates a component‑first presentation strategy: specifications define composition using a prebuilt component library and design tokens, enabling fast, consistent, and accessible interfaces with minimal bespoke UI.

Scope and definitions
- Specification: The normative, machine‑processable description of behavior, contracts, non‑functionals, and presentation mapping.
- Implementation plan: The structured translation of a specification into architecture, data, contracts, and tests.
- Generated code: One possible expression of the specification; human‑written code may coexist when justified.
- Normative language: MUST, SHOULD, and MAY are used as in RFC 2119.

What SDD is and isn’t
- Is: A methodology where specifications are the primary artifact and are validated, versioned, and traced end‑to‑end.
- Isn’t: A specific tool or CLI. Teams integrate SDD concepts into their existing tools, pipelines, and repositories.

## Part I: Core Methodology

### The SDD Philosophy
- Specifications as lingua franca: Specifications are the source of truth. Maintaining software means evolving specifications. Code, tests, and docs are generated expressions of that truth.
- Power inversion: Specifications drive generation; code does not drive design. This reduces the gap between intent and implementation.
- Intent‑driven development: Teams express intent in natural language, models, diagrams, and design assets. AI performs mechanical transformation into working systems, with human review.
- Composition over customization (presentation): Presentation is composed from existing, reusable components governed by design tokens. New custom UI is exceptional and governed.

### The Constitutional Foundation
An organizational “constitution” governs how specifications become systems. It enforces consistency, quality, and maintainability across implementations.

Core articles (adapt to your context):
1. Modularity Mandate: Features are composed of cohesive, reusable components.
2. Interface Imperative: All functionality is exposed via well‑defined interfaces and contracts.
3. Test‑First Principle: Every requirement is verifiable; tests are produced before or alongside implementation.
4. Simplicity Gate: Complexity is capped; deviations require explicit justification.
5. Integration‑First Testing: Prefer realistic environments to mocks where feasible.
6. Security by Design: Specify controls early with verifiable criteria.
7. Observability Requirement: Systems MUST be monitorable, diagnosable, and auditable.
8. Composition‑First UI: Use existing component libraries and tokens; new components require governance.
9. Accessibility Baseline: Interfaces meet defined standards (e.g., WCAG 2.2 AA) by default.
10. Traceability: Every requirement links to contracts, code, tests, and telemetry.
11. Versioned Change: Specifications, models, and generators are version‑controlled with review.
12. AI Accountability: AI assistance is logged, reviewed, and bounded by trust policies.

AI trust boundaries (normative)
- Record for each AI‑assisted change: model/version, prompts or templates, parameters, inputs, outputs, reviewer, and decision.
- Define “no‑go” areas (e.g., cryptography, auth core, privacy‑sensitive transforms) where AI generation requires explicit approval.
- Require deterministic or bounded‑variance generation for critical artifacts (e.g., contracts).

### The SDD Workflow
Phase 1: Vision to Specification
- Iterative requirements discovery via structured dialogue
- Ambiguity resolution through measurable criteria and examples
- Stakeholder validation and conflict resolution
- Quality assurance against specification standards

Phase 2: Specification to Implementation Plan
- Architecture analysis and component identification
- Presentation mapping to existing components and tokens
- Contract and schema design (APIs, events, data models)
- Testing strategy and acceptance criteria
- Security, performance, privacy, and observability considerations

Phase 3: Plan to Code
- Code generation and/or implementation conforming to architectural and composition principles
- Automated tests derived from acceptance and quality criteria
- Documentation generated from specifications
- Continuous validation against constitutional gates

Phase 4: Feedback and Evolution
- Production metrics and user insights inform specification updates
- Non‑functional issues become explicit requirements
- Incidents drive security and reliability enhancements
- Controlled iteration with governance and traceability

## Part II: Requirements Specification Excellence

### Quality Attributes of Good Specifications (24 distinct)
Essential (clarity and content)
1. Unambiguous: Single interpretation.
2. Correct: Reflects actual needs and intent.
3. Complete: No missing functionality or constraints.
4. Understandable: Clear to all stakeholders.
5. Achievable: Feasible within constraints.
6. Concise: No unnecessary detail.
7. Design‑Independent: States what, not how (except constitutional constraints).
8. Prioritized: Importance and urgency captured.

Precision and testability
9. Verifiable: Objectively testable.
10. Precise: Quantified metrics and exact language.
11. Consistent (Internal): No internal conflicts.
12. Consistent (External): Aligns with policies, standards, and related docs.
13. Atomic: Each requirement expresses one obligation.
14. Non‑Redundant: No duplication.
15. Traceable End‑to‑End: Linked to sources, contracts, tests, and telemetry.
16. Error‑Aware: Includes failure modes and expected behaviors.

Governance and lifecycle
17. Organized: Logical structure and navigation.
18. Cross‑Referenced: Linked dependencies and related items.
19. Stability‑Annotated: Likelihood of change indicated.
20. Version‑Controlled: With change history and rationale.
21. Machine‑Processable: Executable by tools and AI.
22. Electronically Stored: Searchable and accessible.
23. Reusable: Adaptable to similar contexts; templated where appropriate.
24. Modifiable: Structured for safe, localized change.

IDs and traceability conventions
- Use stable IDs: REQ‑###, NFR‑###, CON‑### (contracts), ADR‑###, TEST‑###, OBS‑### (telemetry).
- Every REQ links to at least one TEST and, post‑release, to at least one OBS metric or log/tracing signal.

### Systematic Requirements Discovery
Phase 1: Context Discovery
- Primary problems, outcomes, and stakeholders
- Business processes and value flows
- Integration requirements and constraints
- Budget, timeline, and risk appetite

Phase 2: Functional Requirements
- Core capabilities, workflows, user interactions
- Data processing and transformations
- Interfaces and contracts (internal/external)
- Reporting, analytics, audit needs

Phase 3: Non‑Functional Requirements
- Performance (latency, throughput, capacity)
- Scalability (growth, elasticity, limits)
- Security and compliance (policies, controls, attestations)
- Reliability and availability (SLOs, RTO/RPO)
- Usability and accessibility (standards, success criteria)
- Maintainability and operability (support, diagnostics)
- Privacy and data handling (classification, retention, minimization)

Phase 4: Domain‑Specific Requirements
- Standards, regulations, certifications
- Domain vocabulary and workflows
- Toolchain and ecosystem integrations

Presentation (Component‑First) Addendum
- Component mapping: Map each UI need to an existing component/variant; justify exceptions.
- Tokens: Define brand colors, typography, spacing, radii, elevations; forbid hard‑coded literals in code.
- States: Default, loading, error, disabled; hover/focus/pressed where applicable.
- Accessibility: Roles, labels, keyboard/focus behavior, contrast targets; commit to WCAG 2.2 AA.
- Content constraints: Length limits, localization, truncation/wrapping rules.

### Ambiguity Resolution Techniques
Common sources
- Vague quantifiers (“fast”, “easy”, “secure”)
- Implicit assumptions and undefined terms
- Pronouns without clear antecedents
- Incomplete conditionals or exception handling

Resolution strategies
- Replace adjectives with measurable criteria
- Provide examples and counter‑examples
- Use structured templates for consistency
- Validate via paraphrasing and scenario walkthroughs

Template patterns
- Functional: The system SHALL [action] [object] [condition] WITHIN [timeframe] FOR [user role] WITH [success criteria].
- Non‑Functional: [Attribute] SHALL be [metric] UNDER [conditions] WITH [confidence/percentile].
- Presentation Mapping: The interface SHALL use [ComponentName] variant=[name] size=[name] tokens=[list] content=[spec] states=[list] accessibility=[spec].

### Validation and Quality Assurance
Multi‑perspective validation
- Stakeholder matrix: Validate per role and concern
- Conflict resolution: Document trade‑offs and decisions
- Binary validation: Agree/Disagree with rationale
- Completeness checklists: Functional, non‑functional, presentation, security, privacy

Quality gates (per requirement)
- Testable? Necessary? Non‑conflicting? Feasible?
- Meets applicable quality attributes and has trace links?

## Part III: Architectural Excellence

### Core Architectural Principles
- Single Responsibility; Open/Closed; Liskov Substitution; Interface Segregation; Dependency Inversion
- Separation of Concerns; Modularity; Abstraction and Encapsulation
- DRY, KISS, YAGNI
Design System Integration (Presentation)
- Component library as platform: Compose UIs from known building blocks.
- Tokenization: Style via tokens; no hard‑coded presentation.
- Variant discipline: Prefer variants and composition to bespoke components.
- Accessibility by default: Semantics and interactions built‑in.

### Architectural Decision Framework
Decision process
1. Context analysis: Problem, constraints, drivers
2. Alternatives: Feasible options with evidence
3. Trade‑offs: Impact on quality attributes
4. Decision rationale: Why this choice?
5. Consequences: Risks and mitigations
6. Review: Stakeholder validation

Architecture Decision Records (ADRs)
- Title, Status, Context, Decision, Consequences, Alternatives, Links (REQ/NFR/CON/TEST)

### Quality Attributes Framework
Performance Architecture
- Scalability strategies (horizontal/vertical)
- Latency and throughput optimization
- Resource efficiency

Design considerations
- Caching and invalidation; load distribution
- Async and streaming patterns
- Data indexing and access paths
- Efficient asset delivery

Reliability Architecture
- Availability targets; graceful degradation
- Recovery strategies and backups
- Monitoring and alerting

Design considerations
- Redundancy and failover
- Circuit breakers and bulkheads
- Self‑healing and auto‑remediation
- Chaos testing

Security Architecture
- Authentication and identity assurance
- Authorization and least privilege
- Data protection (in transit/at rest)
- Threat modeling and mitigation

Design considerations
- Secure defaults and fail‑safe design
- Input validation and output encoding
- Secrets management and rotation
- Audit trails, tamper evidence, and SBOM targets

Observability Standards
- SLIs/SLOs per capability; error budget policy
- Required signals: metrics, structured logs, and traces with correlation IDs
- Standard attributes (e.g., trace_id, user_id hash, request_class)

## Part IV: Implementation Templates

### Feature Specification Template
Feature Overview
```markdown
Feature Name: [kebab-case-name]
Purpose: [Business value in one sentence]
User Story: As a [user role], I want [goal] so that [benefit].
Business KPI Impact: [metric + target]
Telemetry Spec (SLIs): [name, unit, target, percentile]
Acceptance Criteria:
- [ ] [Specific, testable condition]
- [ ] [Measurable success metric]
- [ ] [Error and empty-state behavior]
- [ ] [A11y success criteria]
Data Classification: [e.g., Public/Internal/PII/PHI]
Privacy Notes: [collection, minimization, retention]
```

Requirements Analysis
```markdown
Functional Requirements:
- REQ-###: [Detailed requirement]
- REQ-###: [Detailed requirement]
Non-Functional Requirements:
- NFR-###: Performance — [metric, threshold, condition]
- NFR-###: Security — [control, criteria, verification]
- NFR-###: Reliability — [SLO/SLA and guarantees]
Constraints:
- Technical: [limits, dependencies]
- Business: [policies, approvals]
- Operational: [support, schedules]
```

Architecture Analysis
```markdown
Affected Components:
- Data: [entities, schemas, migrations]
- Services: [business logic, integrations]
- Contracts: [endpoints/interfaces, validation]
- Presentation: [screens/views, component composition]
New Components:
- [Name]: [purpose, responsibility, public interface]
Dependencies:
- Internal: [modules/services]
- External: [providers/adapters]
Compatibility & Versioning:
- [contract versions, deprecation window, migration path]
```

### Technical Implementation Plan Template
System Design
```markdown
Architecture Decisions:
- [Decision]: [Rationale, trade-offs]
- [Decision]: [Alternatives considered]
Runtime Topology:
- [services, data stores, queues, regions]
Data Model:
- [entities, relationships, constraints, retention]
Contracts:
- [interface definitions, formats, pre/post-conditions, error model]
Security Considerations:
- Authentication: [method and assurance level]
- Authorization: [policy and scope]
- Data Protection: [classification, encryption, retention]
Resiliency Budget:
- [error budget, retry/backoff, timeouts, idempotency]
```

Implementation Phases
```markdown
Phase 1: Foundation
- [ ] Data model and migrations
- [ ] Core services and contracts
- [ ] Unit tests and static analysis
Phase 2: Business Logic
- [ ] Rules and workflows
- [ ] Integration tests
- [ ] Error handling and recovery
Phase 3: Interfaces
- [ ] Contract implementation
- [ ] Request/response validation
- [ ] Contract tests (consumer/provider)
Phase 4: Presentation (Component-First)
- [ ] Screen specs (component mapping + tokens)
- [ ] Composition using existing components
- [ ] Accessibility verification
- [ ] End-to-end tests
```

Testing Strategy
```markdown
Test Pyramid:
- Unit: Components in isolation
- Integration: Service interaction
- Contract: Interface boundaries (consumer/provider)
- End-to-End: User workflows
Additional:
- Property-based tests (core logic)
- Fuzzing (inputs/parsers)
- Mutation testing budget
- Test data management (synthetic, PII-safe)
Scenarios:
- Happy path; edge cases and boundary conditions
- Failure modes and recovery
- Performance and load
- Accessibility (presentation)
```

### Presentation (Component‑First) Specification Templates
Screen Specification
```markdown
Screen: [Name]
Identifier: [route-or-id]
Components (existing library only):
- [ComponentName]
  - variant: [name]
  - size: [name]
  - props: [key=value, ...]
  - content: [text/slots]
  - state(s): [default|loading|error|disabled]
  - automationId: [identifier]
  - accessibility: [role|label|keyboard behavior]
Layout:
- [Composition using layout components]
Validation (if inputs):
- [FieldName]: [rule, message]
Navigation:
- onSuccess: [destination]
- onBack: [destination]
```

Design Tokens
```markdown
Colors:
- primary|accent|destructive|neutral: [token refs only; no literals]
Typography:
- fontFamily: [name]
- scale: [xs/sm/md/lg/...]
- lineHeights: [values]
Spacing and Radii:
- spacing: [scale]
- radius: [scale]
Shadows/Elevation (if applicable):
- [levels and semantics]
```

Design‑File Annotations
```markdown
Layer naming examples:
- Button.primary.lg
- Input.outline
- ProgressIndicator
Required metadata:
- component, variant, size, content, state
- automationId (stable; not derived from labels)
- accessibility (label/role/hints)
```

### Constitutional Gates Template
Each gate MUST record status and evidence (artifacts, links, metrics).

```markdown
Simplicity Gate
- [ ] Complexity within threshold (e.g., avg cyclomatic ≤ N; public API size ≤ M)
- [ ] No premature optimization (ADR required for exceptions)
- [ ] Minimal dependencies (new deps justified)
- [ ] Clear separation of concerns (no layer violations)

Quality Gate
- [ ] Requirements are testable; tests authored or generated
- [ ] Security & privacy addressed (threat model, data classification)
- [ ] Performance budgets defined (e.g., p95 latency ≤ X under Y RPS)
- [ ] Error handling specified (timeouts/retries/idempotency)
- [ ] Observability requirements captured (metrics, logs, traces)

Architecture Gate
- [ ] Adheres to patterns and interfaces; arch‑lint clean
- [ ] Composable and extensible; boundaries respected
- [ ] ADRs updated and linked
- [ ] Dependencies justified; SBOM updated

Presentation Composition Gate
- [ ] Uses approved components; exceptions approved
- [ ] Tokens applied; no hard‑coded styles
- [ ] States and accessibility verified (0 critical A11y violations)
- [ ] Layer names and metadata conform

Delivery Gate
- [ ] Acceptance criteria traceable to tests (REQ ↔ TEST)
- [ ] Coverage plan complete (critical path ≥ threshold)
- [ ] Deployment, rollback, and progressive rollout defined
- [ ] Monitoring and alerting in place; runbook linked
```

## Part V: Advanced Practices

### Automated Specification Assistance
AI‑Enhanced Discovery and Validation
- Semantic analysis: Extract implicit requirements and assumptions
- Completeness checking: Compare specs to domain models and checklists
- Consistency validation: Detect contradictions and ambiguities
- Quality assessment: Score against the attribute framework

Template‑Driven Generation
- Structured prompts/templates: Enforce format and terminology
- Quality constraints: Auto‑apply gates and thresholds
- Traceability: Link requirements → tests → implementation → telemetry
- Version control: Track evolution and rationale for AI‑assisted changes

### Specification Evolution Management
Change Management Process
1. Impact analysis across components, contracts, and screens
2. Stakeholder review and approval
3. Update propagation to dependent specifications
4. Regenerate or revise implementation and tests
5. Validation testing and release

Continuous Improvement
- Feedback integration from operations and users
- Pattern extraction and reuse
- Quality metrics for specification health
- Process refinement and tool automation

Drift detection
- Contract diffs (e.g., OpenAPI change budgets)
- Component usage audits and token reference checks
- Golden tests for critical behaviors

### Multi‑Implementation Strategies
Parallel Implementations
- A/B testing using the same specification
- Platform variations with consistent contracts
- Performance‑tuned variants
- Risk mitigation via alternate approaches

Evolutionary Architectures
- Incremental modernization
- Strangler‑style replacement
- Feature toggles and staged rollouts
- Backward compatibility and migration paths

## Part VI: Quality Assurance and Governance

### Specification Quality Control
Continuous Validation
- Automated checks and linting (structure, links, policies)
- Peer review and collaborative refinement
- Stakeholder sign‑off at milestones
- Traceability audits from requirement to runtime signals

Quality Metrics
- Completeness score; clarity/ambiguity index
- Consistency rating; testability score
- A11y conformance (presentation); drift incidents
- Error‑budget consumption and SLO attainment

### Architectural Governance
Standards Enforcement
- Constitutional compliance
- Pattern and interface consistency
- ADR discipline and transparency
- Stack and dependency coherence (technology‑agnostic criteria)

Evolution Management
- Change control and approvals
- Impact assessment and risk mitigation
- Migration planning and sunset criteria
- Legacy interoperability and containment

### Implementation Assurance
Code Generation and Implementation Quality
- Template verification and drift detection
- Output quality checks (style, structure, security)
- Coverage thresholds and critical path tests
- Security scanning and policy enforcement; SBOM

Delivery Pipeline Integration
- Automated processing of executable specifications within your existing pipeline
- Quality gates aligned with constitutional checks
- Release readiness verification
- Monitoring and observability as first‑class deliverables

## Part VII: Learning Loops and Theory Building — Experimentation, Specification, and Tacit Knowledge

Why this matters
- Building software is building a shared mental model of the domain. Much of that model begins as tacit knowledge, know‑how you gain only by doing, observing, and probing systems, data, and users.
- Peter Naur’s thesis “Programming as Theory Building” argues the primary product is the programmers’ theory explaining how the world maps into the program and why each part exists; code and documents are expressions of that theory. Loss of the theory leads to patchwork changes and “program death” [8].
- Therefore, SDD and experimentation are complementary learning loops: experiments surface tacit knowledge; specifications capture it as explicit, testable, and generative assets.

Two inner loops (and AI’s roles)
- Experimentation‑first loop (learn)
  - Purpose: Reduce uncertainty quickly; refine the mental model.
  - AI‑assisted experimentation: AI proposes probes, drafts scripts/notebooks, synthesizes data, analyzes traces/logs, suggests hypotheses; humans interpret results and update the theory.
- Specification‑driven loop (build)
  - Purpose: Execute precisely with quality and governance once the model is stable enough.
  - AI‑automated development: AI generates code/tests/docs from clear specs; pipelines enforce constitutional gates and traceability.

Specification as a forcing function
- Drafting contracts, invariants, examples, and state models often exposes unknown unknowns. Use spec‑as‑probe to reveal contradictions early, then validate with small spikes or tracer bullets.

Decision rubric (snap‑test)
- Rate Low/Medium/High: problem clarity, interface stability, technical novelty, data certainty, performance risk, safety/regulatory risk, reversibility.
- If two or more are High (especially novelty/performance/data), start with experimentation; otherwise start with SDD.
- Always define the other loop as the next step: experiments MUST culminate in specs; specs MAY require targeted experiments.

Suitable discovery techniques
- Spikes (throwaway), tracer bullets (thin end‑to‑end), REPL/notebooks
- Microbenchmarks and synthetic load; chaos/resiliency probes
- Wizard‑of‑Oz and paper/interactive prototypes
- Shadow/dual‑write trials; vendor bake‑offs with common scenarios

Governance for experiments (lightweight, but explicit)
- Exploration brief: hypothesis, risks, approach, metrics, exit criteria, timebox
- Isolation: no production writes, no sensitive data, capped cost/blast radius
- Evidence: check in scripts/notebooks/benchmarks, results, and AI prompt/model metadata
- Definition of done: findings, recommendation, confidence, open questions

Hand‑off: convert learning into SDD assets
- Requirements/NFRs: empirical budgets (e.g., p95 ≤ X under Y RPS), data constraints, edge cases
- Contracts: stabilized interfaces, error/backpressure models
- Tests: acceptance, performance, and contract tests derived from probes
- ADRs: choices, alternatives, consequences with evidence
- Observability: promote experimental metrics/logs/traces to SLIs/SLOs
- Decommission: discard or harden prototypes; production code MUST pass constitutional gates

Taxonomy: task suitability

SDD‑suited (specify first)
- Stable workflows and acceptance criteria
- Contract‑driven APIs/events across teams
- CRUD/data transforms with known schemas
- Compliance/audit‑heavy work
- Component‑first UI on established design systems
- Infrastructure with clear invariants; planned migrations with defined states

Experiment‑first (hands‑on first)
- Undocumented/unstable integrations; legacy reverse engineering
- Novel algorithms/ML/prompt exploration
- Performance hunts; capacity planning; tail‑latency work
- Platform/runtime/DB selection and tuning
- Real‑time/streaming interactions not yet characterized
- Early‑stage UX desirability/usability testing

Hybrid (de‑risk, then specify)
- New data sources: profile, then define transforms/SLAs
- New architectural patterns: tracer bullet, then formalize
- Security/resiliency: probes/chaos to set SLOs, then codify controls and budgets

Theory building practices in SDD
- Treat specifications as theory containers
  - For each capability, capture the world‑to‑program mapping, key invariants, design metaphor, why this structure, known similarity classes, and non‑goals.
- Theory Ledger (lightweight, living)
  - Metaphors and narratives; examples/counter‑examples; similarity heuristics (“treat X like Y unless Z”); links to ADRs/tests/contracts
  - Update the ledger whenever specs or ADRs change.
- Theory‑preserving gates and signals
  - Explainability: at least two team members can state why each part exists and predict effects of a change.
  - Observability: domain‑level events and invariant checks that reflect the theory.
  - Prohibit “patches” that bypass invariants; require refactoring when changes conflict with the theory.
- Onboarding and education
  - Guided real modifications; emphasis on explanation and prediction
  - Convert discoveries from hands‑on work into specs and ledger entries

Tradeoffs and principles
- Problems of software are often problems of conception, not execution. Generating code faster cannot repair a flawed theory; learning loops can.
- Experiments trade early traceability/governance for speed of learning; hedge with timeboxes, isolation, and rigorous capture of evidence.
- Specifications trade speed of discovery for precision and repeatability; use spec‑as‑probe to keep learning alive without losing discipline.

Anti‑patterns
- Spec theater: detailed specs for unknowns with no empirical grounding
- Perma‑spike: experiments without timeboxes or conversion to specs
- Prototype‑in‑prod: “temporary” code that bypasses gates and ossifies the wrong theory

## Conclusion: A Stable Framework for an AI‑Accelerated Future
SDD treats specifications as executable assets that generate systems. By coupling rigorous specification quality with a component‑first presentation strategy and design tokens, teams achieve speed, consistency, accessibility, and maintainability—without defaulting to bespoke UI.

This unified, technology‑agnostic methodology brings together requirements engineering, architecture, and AI‑assisted generation. The result is faster cycles, higher quality, and stronger alignment with business intent. Maintain discipline around specification quality, enforce constitutional principles and trust boundaries, and let AI transform clear intent into reliable implementations.

## References

1. Ali, S. W., Ahmed, Q. A. & Shafi, I. Process to enhance the quality of software requirement specification document. in 2018 International Conference on Engineering and Emerging Technologies (ICEET) 1–7 (IEEE, Lahore, Pakistan, 2018). doi:10.1109/ICEET1.2018.8338619.
2. Anuar, U., Ahmad, S. & Emran, N. A. A simplified systematic literature review: Improving Software Requirements Specification quality with boilerplates. in 2015 9th Malaysian Software Engineering Conference (MySEC) 99–105 (IEEE, Kuala Lumpur, Malaysia, 2015). doi:10.1109/MySEC.2015.7475203.
3. Davis, A. et al. Identifying and measuring quality in a software requirements specification. in [1993] Proceedings First International Software Metrics Symposium 141–152 (IEEE Comput. Soc. Press, Baltimore, MD, USA, 1993). doi:10.1109/METRIC.1993.263792.
4. Giakoumakis, E. A. & Xylomenos, G. Evaluation and selection criteria for software requirements specification standards. Softw. Eng. J. UK 11, 307 (1996).
5. Naur, P. Programming as theory building. Microprocessing and Microprogramming 15, 253–261 (1985).
6. Nicolás, J. & Toval, A. On the generation of requirements specifications from software engineering models: A systematic literature review. Information and Software Technology 51, 1291–1307 (2009).
7. Osman, M. H. & Zaharin, M. F. Ambiguous Software Requirement Specification Detection: An Automated Approach. (2018).
8. spec-kit/spec-driven.md at main · github/spec-kit · GitHub. https://github.com/github/spec-kit/blob/main/spec-driven.md.
