;; title: medication-use-evaluator
;; version: 1.0.0
;; summary: Hospital Pharmacy Medication Use Evaluation Contract
;; description: Reviews prescribing patterns, identifies opportunities, implements interventions, and optimizes therapy

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-status (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-data (err u105))
(define-constant err-invalid-score (err u106))

;; Review status constants
(define-constant status-initiated u1)
(define-constant status-data-collection u2)
(define-constant status-analysis u3)
(define-constant status-intervention-planning u4)
(define-constant status-implementation u5)
(define-constant status-follow-up u6)
(define-constant status-completed u7)

;; Intervention type constants
(define-constant intervention-education u1)
(define-constant intervention-protocol-change u2)
(define-constant intervention-formulary-restriction u3)
(define-constant intervention-system-alert u4)
(define-constant intervention-policy-revision u5)

;; Data Variables
(define-data-var review-counter uint u0)
(define-data-var pattern-counter uint u0)
(define-data-var intervention-counter uint u0)
(define-data-var outcome-counter uint u0)

;; Data Maps
(define-map medication-reviews
  uint
  {
    medication-name: (string-ascii 100),
    review-type: (string-ascii 50),
    initiated-by: principal,
    start-block: uint,
    status: uint,
    priority: uint,
    target-completion-block: uint
  }
)

(define-map prescribing-patterns
  uint
  {
    review-id: uint,
    provider-id: (string-ascii 50),
    medication-class: (string-ascii 100),
    total-prescriptions: uint,
    appropriate-use: uint,
    inappropriate-use: uint,
    analysis-block: uint,
    notes: (string-ascii 300)
  }
)

(define-map improvement-opportunities
  { review-id: uint, opportunity-id: uint }
  {
    category: (string-ascii 100),
    description: (string-ascii 300),
    impact-level: uint,
    estimated-savings: uint,
    identified-block: uint,
    addressed: bool
  }
)

(define-map interventions
  uint
  {
    review-id: uint,
    intervention-type: uint,
    description: (string-ascii 300),
    implemented-by: principal,
    implementation-block: uint,
    target-providers: uint,
    completed: bool
  }
)

(define-map therapy-outcomes
  uint
  {
    review-id: uint,
    intervention-id: uint,
    outcome-measure: (string-ascii 100),
    baseline-value: uint,
    post-intervention-value: uint,
    improvement-percentage: uint,
    measurement-block: uint
  }
)

(define-map utilization-metrics
  { review-id: uint, metric-id: uint }
  {
    metric-name: (string-ascii 100),
    metric-value: uint,
    benchmark-value: uint,
    collection-block: uint
  }
)

(define-map pharmacist-roles
  principal
  { is-pharmacist: bool, assigned-block: uint }
)

(define-map administrator-roles
  principal
  { is-admin: bool, assigned-block: uint }
)

;; Initialize contract owner as administrator
(map-set administrator-roles contract-owner { is-admin: true, assigned-block: block-height })

;; Private Functions
(define-private (is-administrator (user principal))
  (default-to false (get is-admin (map-get? administrator-roles user)))
)

(define-private (is-pharmacist (user principal))
  (default-to false (get is-pharmacist (map-get? pharmacist-roles user)))
)

(define-private (is-authorized-reviewer (user principal))
  (or (is-administrator user) (is-pharmacist user))
)

;; Public Functions

;; Role Management
(define-public (add-administrator (new-admin principal))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (ok (map-set administrator-roles new-admin { is-admin: true, assigned-block: block-height }))
  )
)

(define-public (add-pharmacist (pharmacist principal))
  (begin
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (ok (map-set pharmacist-roles pharmacist { is-pharmacist: true, assigned-block: block-height }))
  )
)

(define-public (remove-pharmacist (pharmacist principal))
  (begin
    (asserts! (is-administrator tx-sender) err-unauthorized)
    (ok (map-set pharmacist-roles pharmacist { is-pharmacist: false, assigned-block: block-height }))
  )
)

;; Medication Review Management
(define-public (initiate-medication-review
  (medication-name (string-ascii 100))
  (review-type (string-ascii 50))
  (priority uint)
  (target-completion-block uint)
)
  (let
    (
      (review-id (+ (var-get review-counter) u1))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (asserts! (<= priority u10) err-invalid-data)
    (map-set medication-reviews review-id
      {
        medication-name: medication-name,
        review-type: review-type,
        initiated-by: tx-sender,
        start-block: block-height,
        status: status-initiated,
        priority: priority,
        target-completion-block: target-completion-block
      }
    )
    (var-set review-counter review-id)
    (ok review-id)
  )
)

(define-public (update-review-status (review-id uint) (new-status uint))
  (let
    (
      (review (unwrap! (map-get? medication-reviews review-id) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (asserts! (<= new-status status-completed) err-invalid-status)
    (map-set medication-reviews review-id (merge review { status: new-status }))
    (ok true)
  )
)

;; Prescribing Pattern Analysis
(define-public (record-prescribing-pattern
  (review-id uint)
  (provider-id (string-ascii 50))
  (medication-class (string-ascii 100))
  (total-prescriptions uint)
  (appropriate-use uint)
  (inappropriate-use uint)
  (notes (string-ascii 300))
)
  (let
    (
      (pattern-id (+ (var-get pattern-counter) u1))
      (review (unwrap! (map-get? medication-reviews review-id) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (asserts! (is-eq (+ appropriate-use inappropriate-use) total-prescriptions) err-invalid-data)
    (map-set prescribing-patterns pattern-id
      {
        review-id: review-id,
        provider-id: provider-id,
        medication-class: medication-class,
        total-prescriptions: total-prescriptions,
        appropriate-use: appropriate-use,
        inappropriate-use: inappropriate-use,
        analysis-block: block-height,
        notes: notes
      }
    )
    (var-set pattern-counter pattern-id)
    (ok pattern-id)
  )
)

;; Improvement Opportunity Identification
(define-public (identify-improvement-opportunity
  (review-id uint)
  (opportunity-id uint)
  (category (string-ascii 100))
  (description (string-ascii 300))
  (impact-level uint)
  (estimated-savings uint)
)
  (let
    (
      (review (unwrap! (map-get? medication-reviews review-id) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (asserts! (<= impact-level u10) err-invalid-score)
    (map-set improvement-opportunities { review-id: review-id, opportunity-id: opportunity-id }
      {
        category: category,
        description: description,
        impact-level: impact-level,
        estimated-savings: estimated-savings,
        identified-block: block-height,
        addressed: false
      }
    )
    (ok true)
  )
)

(define-public (mark-opportunity-addressed (review-id uint) (opportunity-id uint))
  (let
    (
      (opportunity (unwrap! (map-get? improvement-opportunities { review-id: review-id, opportunity-id: opportunity-id }) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (map-set improvement-opportunities { review-id: review-id, opportunity-id: opportunity-id }
      (merge opportunity { addressed: true })
    )
    (ok true)
  )
)

;; Intervention Implementation
(define-public (implement-intervention
  (review-id uint)
  (intervention-type uint)
  (description (string-ascii 300))
  (target-providers uint)
)
  (let
    (
      (intervention-id (+ (var-get intervention-counter) u1))
      (review (unwrap! (map-get? medication-reviews review-id) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (asserts! (<= intervention-type intervention-policy-revision) err-invalid-data)
    (map-set interventions intervention-id
      {
        review-id: review-id,
        intervention-type: intervention-type,
        description: description,
        implemented-by: tx-sender,
        implementation-block: block-height,
        target-providers: target-providers,
        completed: false
      }
    )
    (var-set intervention-counter intervention-id)
    (ok intervention-id)
  )
)

(define-public (mark-intervention-completed (intervention-id uint))
  (let
    (
      (intervention (unwrap! (map-get? interventions intervention-id) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (map-set interventions intervention-id (merge intervention { completed: true }))
    (ok true)
  )
)

;; Therapy Optimization and Outcome Tracking
(define-public (record-therapy-outcome
  (review-id uint)
  (intervention-id uint)
  (outcome-measure (string-ascii 100))
  (baseline-value uint)
  (post-intervention-value uint)
)
  (let
    (
      (outcome-id (+ (var-get outcome-counter) u1))
      (review (unwrap! (map-get? medication-reviews review-id) err-not-found))
      (intervention (unwrap! (map-get? interventions intervention-id) err-not-found))
      (improvement (if (> baseline-value u0)
        (/ (* (if (> post-intervention-value baseline-value)
                (- post-intervention-value baseline-value)
                u0) u100) baseline-value)
        u0))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (map-set therapy-outcomes outcome-id
      {
        review-id: review-id,
        intervention-id: intervention-id,
        outcome-measure: outcome-measure,
        baseline-value: baseline-value,
        post-intervention-value: post-intervention-value,
        improvement-percentage: improvement,
        measurement-block: block-height
      }
    )
    (var-set outcome-counter outcome-id)
    (ok outcome-id)
  )
)

;; Utilization Metrics
(define-public (record-utilization-metric
  (review-id uint)
  (metric-id uint)
  (metric-name (string-ascii 100))
  (metric-value uint)
  (benchmark-value uint)
)
  (let
    (
      (review (unwrap! (map-get? medication-reviews review-id) err-not-found))
    )
    (asserts! (is-authorized-reviewer tx-sender) err-unauthorized)
    (map-set utilization-metrics { review-id: review-id, metric-id: metric-id }
      {
        metric-name: metric-name,
        metric-value: metric-value,
        benchmark-value: benchmark-value,
        collection-block: block-height
      }
    )
    (ok true)
  )
)

;; Read-Only Functions

(define-read-only (get-medication-review (review-id uint))
  (ok (map-get? medication-reviews review-id))
)

(define-read-only (get-prescribing-pattern (pattern-id uint))
  (ok (map-get? prescribing-patterns pattern-id))
)

(define-read-only (get-improvement-opportunity (review-id uint) (opportunity-id uint))
  (ok (map-get? improvement-opportunities { review-id: review-id, opportunity-id: opportunity-id }))
)

(define-read-only (get-intervention (intervention-id uint))
  (ok (map-get? interventions intervention-id))
)

(define-read-only (get-therapy-outcome (outcome-id uint))
  (ok (map-get? therapy-outcomes outcome-id))
)

(define-read-only (get-utilization-metric (review-id uint) (metric-id uint))
  (ok (map-get? utilization-metrics { review-id: review-id, metric-id: metric-id }))
)

(define-read-only (get-total-reviews)
  (ok (var-get review-counter))
)

(define-read-only (get-total-patterns)
  (ok (var-get pattern-counter))
)

(define-read-only (get-total-interventions)
  (ok (var-get intervention-counter))
)

(define-read-only (get-total-outcomes)
  (ok (var-get outcome-counter))
)

(define-read-only (is-admin (user principal))
  (ok (is-administrator user))
)

(define-read-only (is-authorized-user (user principal))
  (ok (is-authorized-reviewer user))
)

(define-read-only (calculate-appropriateness-rate (pattern-id uint))
  (match (map-get? prescribing-patterns pattern-id)
    pattern
      (if (> (get total-prescriptions pattern) u0)
        (ok (some (/ (* (get appropriate-use pattern) u100) (get total-prescriptions pattern))))
        (ok none)
      )
    (ok none)
  )
)

