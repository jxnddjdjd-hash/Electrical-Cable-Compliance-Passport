;; Recall and Substitution Handling Contract
;; Manages product recalls and equivalency approvals

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-INPUT (err u400))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Severity levels
(define-constant SEVERITY-CRITICAL u5)
(define-constant SEVERITY-HIGH u4)
(define-constant SEVERITY-MEDIUM u3)
(define-constant SEVERITY-LOW u2)

;; Product recalls
(define-map product-recalls
  { recall-id: (string-ascii 50) }
  {
    affected-products: (list 20 (string-ascii 50)),
    recall-reason: (string-ascii 500),
    severity-level: uint,
    issue-date: uint,
    effective-date: uint,
    recall-authority: (string-ascii 100),
    safety-risk: (string-ascii 300),
    remediation-action: (string-ascii 500),
    recall-status: (string-ascii 20),
    contact-information: (string-ascii 200),
    deadline: uint,
    issued-by: principal
  }
)

;; Affected installations
(define-map affected-installations
  { recall-id: (string-ascii 50), installation-id: (string-ascii 50) }
  {
    building-location: (string-ascii 200),
    installation-date: uint,
    cable-quantity: uint,
    responsible-party: principal,
    notification-sent: bool,
    notification-date: uint,
    remediation-status: (string-ascii 30),
    remediation-date: uint,
    verification-required: bool
  }
)

;; Cable equivalencies
(define-map cable-equivalencies
  { equivalency-id: (string-ascii 50) }
  {
    original-cable: (string-ascii 100),
    substitute-cable: (string-ascii 100),
    equivalency-type: (string-ascii 50),
    technical-justification: (string-ascii 500),
    approval-authority: (string-ascii 100),
    approval-date: uint,
    expiry-date: uint,
    conditions: (string-ascii 300),
    approved-by: principal,
    is-active: bool
  }
)

;; Substitution requests
(define-map substitution-requests
  { request-id: (string-ascii 50) }
  {
    installation-id: (string-ascii 50),
    original-specification: (string-ascii 100),
    proposed-substitute: (string-ascii 100),
    justification: (string-ascii 400),
    technical-review: (string-ascii 400),
    request-date: uint,
    requested-by: principal,
    reviewer: (optional principal),
    approval-status: (string-ascii 20),
    approval-date: uint,
    conditions: (string-ascii 300)
  }
)

;; Authorized managers
(define-map authorized-managers
  { manager: principal }
  {
    organization: (string-ascii 100),
    authority-level: uint,
    specialization: (string-ascii 100),
    authorization-date: uint,
    expiry-date: uint,
    is-active: bool
  }
)

;; Data variables
(define-data-var notification-sequence uint u0)

;; Private helper functions
(define-private (is-authorized-manager (manager principal))
  (or 
    (is-eq manager CONTRACT-OWNER)
    (match (map-get? authorized-managers { manager: manager })
      auth (and 
        (get is-active auth)
        (> (get expiry-date auth) stacks-block-height)
      )
      false
    )
  )
)

(define-private (calculate-risk-score (likelihood uint) (impact uint))
  (* likelihood impact)
)

;; Public functions
(define-public (issue-product-recall
  (recall-id (string-ascii 50))
  (affected-products (list 20 (string-ascii 50)))
  (recall-reason (string-ascii 500))
  (severity-level uint)
  (effective-date uint)
  (recall-authority (string-ascii 100))
  (safety-risk (string-ascii 300))
  (remediation-action (string-ascii 500))
  (contact-info (string-ascii 200))
  (deadline uint)
)
  (begin
    (asserts! (is-authorized-manager tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? product-recalls { recall-id: recall-id })) ERR-ALREADY-EXISTS)
    (asserts! (<= severity-level SEVERITY-CRITICAL) ERR-INVALID-INPUT)
    (asserts! (> effective-date stacks-block-height) ERR-INVALID-INPUT)
    
    (map-set product-recalls
      { recall-id: recall-id }
      {
        affected-products: affected-products,
        recall-reason: recall-reason,
        severity-level: severity-level,
        issue-date: stacks-block-height,
        effective-date: effective-date,
        recall-authority: recall-authority,
        safety-risk: safety-risk,
        remediation-action: remediation-action,
        recall-status: "ACTIVE",
        contact-information: contact-info,
        deadline: deadline,
        issued-by: tx-sender
      }
    )
    (ok recall-id)
  )
)

(define-public (approve-cable-equivalency
  (equivalency-id (string-ascii 50))
  (original-cable (string-ascii 100))
  (substitute-cable (string-ascii 100))
  (equivalency-type (string-ascii 50))
  (technical-justification (string-ascii 500))
  (approval-authority (string-ascii 100))
  (expiry-date uint)
  (conditions (string-ascii 300))
)
  (begin
    (asserts! (is-authorized-manager tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? cable-equivalencies { equivalency-id: equivalency-id })) ERR-ALREADY-EXISTS)
    (asserts! (> expiry-date stacks-block-height) ERR-INVALID-INPUT)
    
    (map-set cable-equivalencies
      { equivalency-id: equivalency-id }
      {
        original-cable: original-cable,
        substitute-cable: substitute-cable,
        equivalency-type: equivalency-type,
        technical-justification: technical-justification,
        approval-authority: approval-authority,
        approval-date: stacks-block-height,
        expiry-date: expiry-date,
        conditions: conditions,
        approved-by: tx-sender,
        is-active: true
      }
    )
    (ok equivalency-id)
  )
)

(define-public (submit-substitution-request
  (request-id (string-ascii 50))
  (installation-id (string-ascii 50))
  (original-spec (string-ascii 100))
  (proposed-substitute (string-ascii 100))
  (justification (string-ascii 400))
)
  (begin
    (asserts! (is-none (map-get? substitution-requests { request-id: request-id })) ERR-ALREADY-EXISTS)
    
    (map-set substitution-requests
      { request-id: request-id }
      {
        installation-id: installation-id,
        original-specification: original-spec,
        proposed-substitute: proposed-substitute,
        justification: justification,
        technical-review: "",
        request-date: stacks-block-height,
        requested-by: tx-sender,
        reviewer: none,
        approval-status: "PENDING",
        approval-date: u0,
        conditions: ""
      }
    )
    (ok request-id)
  )
)

(define-public (authorize-manager
  (manager principal)
  (organization (string-ascii 100))
  (authority-level uint)
  (specialization (string-ascii 100))
  (expiry-date uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set authorized-managers
      { manager: manager }
      {
        organization: organization,
        authority-level: authority-level,
        specialization: specialization,
        authorization-date: stacks-block-height,
        expiry-date: expiry-date,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-recall-info (recall-id (string-ascii 50)))
  (map-get? product-recalls { recall-id: recall-id })
)

(define-read-only (get-affected-installation 
  (recall-id (string-ascii 50)) 
  (installation-id (string-ascii 50))
)
  (map-get? affected-installations { recall-id: recall-id, installation-id: installation-id })
)

(define-read-only (get-equivalency-info (equivalency-id (string-ascii 50)))
  (map-get? cable-equivalencies { equivalency-id: equivalency-id })
)

(define-read-only (get-substitution-request (request-id (string-ascii 50)))
  (map-get? substitution-requests { request-id: request-id })
)

(define-read-only (is-manager-authorized (manager principal))
  (is-authorized-manager manager)
)

(define-read-only (check-recall-status (product-id (string-ascii 50)))
  {
    product-id: product-id,
    active-recalls: (list),
    substitution-available: false,
    remediation-required: false
  }
)