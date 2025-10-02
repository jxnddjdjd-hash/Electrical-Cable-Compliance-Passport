;; Batch and Reel Traceability Contract
;; Manages supply chain tracking from manufacturer to installation

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-INPUT (err u400))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Manufacturing batch records
(define-map manufacturing-batches
  { batch-id: (string-ascii 50) }
  {
    manufacturer: (string-ascii 100),
    production-date: uint,
    cable-specification: (string-ascii 100),
    total-quantity: uint,
    remaining-quantity: uint,
    quality-grade: (string-ascii 20),
    batch-notes: (string-ascii 300),
    created-by: principal,
    is-active: bool
  }
)

;; Individual reel tracking
(define-map cable-reels
  { reel-id: (string-ascii 50) }
  {
    batch-id: (string-ascii 50),
    manufacturer: (string-ascii 100),
    reel-length: uint,
    remaining-length: uint,
    cable-type: (string-ascii 100),
    production-date: uint,
    location: (string-ascii 100),
    custodian: principal,
    status: (string-ascii 20),
    last-updated: uint
  }
)

;; Cable pull records
(define-map cable-pulls
  { pull-id: (string-ascii 50) }
  {
    reel-id: (string-ascii 50),
    circuit-id: (string-ascii 50),
    installation-location: (string-ascii 200),
    length-used: uint,
    pull-date: uint,
    installer: principal,
    pull-notes: (string-ascii 300),
    inspection-status: (string-ascii 20)
  }
)

;; Circuit installations
(define-map circuit-installations
  { circuit-id: (string-ascii 50) }
  {
    building-id: (string-ascii 50),
    floor-level: (string-ascii 20),
    room-number: (string-ascii 20),
    panel-designation: (string-ascii 50),
    circuit-purpose: (string-ascii 100),
    installation-date: uint,
    commissioned-by: principal,
    final-inspection: bool
  }
)

;; Authorized handlers
(define-map authorized-handlers
  { handler: principal }
  {
    organization: (string-ascii 100),
    handler-type: (string-ascii 50),
    authorization-date: uint,
    is-active: bool
  }
)

;; Private helper functions
(define-private (is-authorized-handler (handler principal))
  (or 
    (is-eq handler CONTRACT-OWNER)
    (match (map-get? authorized-handlers { handler: handler })
      auth (get is-active auth)
      false
    )
  )
)

(define-private (is-valid-quantity (quantity uint))
  (> quantity u0)
)

;; Public functions
(define-public (create-manufacturing-batch
  (batch-id (string-ascii 50))
  (manufacturer (string-ascii 100))
  (cable-spec (string-ascii 100))
  (total-qty uint)
  (quality-grade (string-ascii 20))
  (notes (string-ascii 300))
)
  (begin
    (asserts! (is-authorized-handler tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? manufacturing-batches { batch-id: batch-id })) ERR-ALREADY-EXISTS)
    (asserts! (is-valid-quantity total-qty) ERR-INVALID-INPUT)
    
    (map-set manufacturing-batches
      { batch-id: batch-id }
      {
        manufacturer: manufacturer,
        production-date: stacks-block-height,
        cable-specification: cable-spec,
        total-quantity: total-qty,
        remaining-quantity: total-qty,
        quality-grade: quality-grade,
        batch-notes: notes,
        created-by: tx-sender,
        is-active: true
      }
    )
    (ok batch-id)
  )
)

(define-public (register-cable-reel
  (reel-id (string-ascii 50))
  (batch-id (string-ascii 50))
  (manufacturer (string-ascii 100))
  (reel-length uint)
  (cable-type (string-ascii 100))
  (location (string-ascii 100))
  (custodian principal)
)
  (let ((batch (unwrap! (map-get? manufacturing-batches { batch-id: batch-id }) ERR-NOT-FOUND)))
    (asserts! (is-authorized-handler tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? cable-reels { reel-id: reel-id })) ERR-ALREADY-EXISTS)
    (asserts! (is-valid-quantity reel-length) ERR-INVALID-INPUT)
    
    (map-set cable-reels
      { reel-id: reel-id }
      {
        batch-id: batch-id,
        manufacturer: manufacturer,
        reel-length: reel-length,
        remaining-length: reel-length,
        cable-type: cable-type,
        production-date: (get production-date batch),
        location: location,
        custodian: custodian,
        status: "AVAILABLE",
        last-updated: stacks-block-height
      }
    )
    (ok reel-id)
  )
)

(define-public (record-cable-pull
  (pull-id (string-ascii 50))
  (reel-id (string-ascii 50))
  (circuit-id (string-ascii 50))
  (install-location (string-ascii 200))
  (length-used uint)
  (notes (string-ascii 300))
)
  (let ((reel (unwrap! (map-get? cable-reels { reel-id: reel-id }) ERR-NOT-FOUND)))
    (asserts! (is-authorized-handler tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? cable-pulls { pull-id: pull-id })) ERR-ALREADY-EXISTS)
    (asserts! (>= (get remaining-length reel) length-used) ERR-INVALID-INPUT)
    (asserts! (is-valid-quantity length-used) ERR-INVALID-INPUT)
    
    (map-set cable-pulls
      { pull-id: pull-id }
      {
        reel-id: reel-id,
        circuit-id: circuit-id,
        installation-location: install-location,
        length-used: length-used,
        pull-date: stacks-block-height,
        installer: tx-sender,
        pull-notes: notes,
        inspection-status: "PENDING"
      }
    )
    (ok pull-id)
  )
)

(define-public (authorize-handler 
  (handler principal) 
  (org (string-ascii 100)) 
  (handler-type (string-ascii 50))
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set authorized-handlers
      { handler: handler }
      {
        organization: org,
        handler-type: handler-type,
        authorization-date: stacks-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-batch-info (batch-id (string-ascii 50)))
  (map-get? manufacturing-batches { batch-id: batch-id })
)

(define-read-only (get-reel-info (reel-id (string-ascii 50)))
  (map-get? cable-reels { reel-id: reel-id })
)

(define-read-only (get-pull-record (pull-id (string-ascii 50)))
  (map-get? cable-pulls { pull-id: pull-id })
)

(define-read-only (get-circuit-info (circuit-id (string-ascii 50)))
  (map-get? circuit-installations { circuit-id: circuit-id })
)

(define-read-only (trace-cable-source (circuit-id (string-ascii 50)))
  (map-get? circuit-installations { circuit-id: circuit-id })
)