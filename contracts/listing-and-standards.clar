;; Listing and Standards Contract
;; Manages UL/IEC listings, flame ratings, and halogen-free attestations

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-INPUT (err u400))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Cable listings storage
(define-map cable-listings
  { cable-id: (string-ascii 50) }
  {
    manufacturer: (string-ascii 100),
    product-name: (string-ascii 100),
    ul-listing-number: (string-ascii 50),
    iec-standard: (string-ascii 50),
    flame-rating: (string-ascii 20),
    halogen-free: bool,
    temperature-rating: uint,
    voltage-rating: uint,
    conductor-size: (string-ascii 20),
    insulation-type: (string-ascii 50),
    certification-date: uint,
    expiry-date: uint,
    approved-by: principal,
    is-active: bool
  }
)

;; Standards database
(define-map standards-database
  { standard-id: (string-ascii 50) }
  {
    standard-name: (string-ascii 100),
    organization: (string-ascii 50),
    version: (string-ascii 20),
    description: (string-ascii 200),
    requirements: (string-ascii 500),
    effective-date: uint,
    revision-date: uint,
    is-current: bool
  }
)

;; Authorized certifiers
(define-map authorized-certifiers
  { certifier: principal }
  {
    organization-name: (string-ascii 100),
    certification-scope: (string-ascii 200),
    authorization-date: uint,
    is-active: bool
  }
)

;; Listing audit history
(define-map listing-history
  { cable-id: (string-ascii 50), sequence: uint }
  {
    action: (string-ascii 50),
    previous-value: (string-ascii 200),
    new-value: (string-ascii 200),
    updated-by: principal,
    timestamp: uint,
    reason: (string-ascii 200)
  }
)

;; Data variables
(define-data-var history-sequence uint u0)

;; Private helper functions
(define-private (is-authorized (caller principal))
  (or 
    (is-eq caller CONTRACT-OWNER)
    (is-some (map-get? authorized-certifiers { certifier: caller }))
  )
)

(define-private (is-valid-cable-id (cable-id (string-ascii 50)))
  (and 
    (> (len cable-id) u0)
    (<= (len cable-id) u50)
  )
)

(define-private (is-certification-current (expiry-date uint))
  (> expiry-date stacks-block-height)
)

(define-private (add-to-history 
  (cable-id (string-ascii 50)) 
  (action (string-ascii 50)) 
  (prev (string-ascii 200)) 
  (new (string-ascii 200)) 
  (reason (string-ascii 200))
)
  (let ((seq (+ (var-get history-sequence) u1)))
    (var-set history-sequence seq)
    (map-set listing-history
      { cable-id: cable-id, sequence: seq }
      {
        action: action,
        previous-value: prev,
        new-value: new,
        updated-by: tx-sender,
        timestamp: stacks-block-height,
        reason: reason
      }
    )
  )
)

;; Public functions
(define-public (register-cable-listing
  (cable-id (string-ascii 50))
  (manufacturer (string-ascii 100))
  (product-name (string-ascii 100))
  (ul-listing (string-ascii 50))
  (iec-standard (string-ascii 50))
  (flame-rating (string-ascii 20))
  (halogen-free bool)
  (temp-rating uint)
  (voltage-rating uint)
  (conductor-size (string-ascii 20))
  (insulation-type (string-ascii 50))
  (cert-date uint)
  (expiry-date uint)
)
  (begin
    (asserts! (is-authorized tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-valid-cable-id cable-id) ERR-INVALID-INPUT)
    (asserts! (is-none (map-get? cable-listings { cable-id: cable-id })) ERR-ALREADY-EXISTS)
    (asserts! (> expiry-date cert-date) ERR-INVALID-INPUT)
    
    (map-set cable-listings
      { cable-id: cable-id }
      {
        manufacturer: manufacturer,
        product-name: product-name,
        ul-listing-number: ul-listing,
        iec-standard: iec-standard,
        flame-rating: flame-rating,
        halogen-free: halogen-free,
        temperature-rating: temp-rating,
        voltage-rating: voltage-rating,
        conductor-size: conductor-size,
        insulation-type: insulation-type,
        certification-date: cert-date,
        expiry-date: expiry-date,
        approved-by: tx-sender,
        is-active: true
      }
    )
    
    (add-to-history cable-id "REGISTERED" "" (concat manufacturer " ") "Initial registration")
    (ok cable-id)
  )
)

(define-public (update-certification-expiry 
  (cable-id (string-ascii 50)) 
  (new-expiry uint) 
  (reason (string-ascii 200))
)
  (let ((listing (unwrap! (map-get? cable-listings { cable-id: cable-id }) ERR-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-UNAUTHORIZED)
    (asserts! (> new-expiry stacks-block-height) ERR-INVALID-INPUT)
    
    (map-set cable-listings
      { cable-id: cable-id }
      (merge listing { expiry-date: new-expiry })
    )
    
    (add-to-history cable-id "EXPIRY_UPDATED" "old-date" "new-date" reason)
    (ok true)
  )
)

(define-public (revoke-listing (cable-id (string-ascii 50)) (reason (string-ascii 200)))
  (let ((listing (unwrap! (map-get? cable-listings { cable-id: cable-id }) ERR-NOT-FOUND)))
    (asserts! (is-authorized tx-sender) ERR-UNAUTHORIZED)
    
    (map-set cable-listings
      { cable-id: cable-id }
      (merge listing { is-active: false })
    )
    
    (add-to-history cable-id "REVOKED" "ACTIVE" "INACTIVE" reason)
    (ok true)
  )
)

(define-public (add-standard
  (standard-id (string-ascii 50))
  (name (string-ascii 100))
  (organization (string-ascii 50))
  (version (string-ascii 20))
  (description (string-ascii 200))
  (requirements (string-ascii 500))
  (effective-date uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? standards-database { standard-id: standard-id })) ERR-ALREADY-EXISTS)
    
    (map-set standards-database
      { standard-id: standard-id }
      {
        standard-name: name,
        organization: organization,
        version: version,
        description: description,
        requirements: requirements,
        effective-date: effective-date,
        revision-date: stacks-block-height,
        is-current: true
      }
    )
    (ok true)
  )
)

(define-public (authorize-certifier 
  (certifier principal) 
  (org-name (string-ascii 100)) 
  (scope (string-ascii 200))
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set authorized-certifiers
      { certifier: certifier }
      {
        organization-name: org-name,
        certification-scope: scope,
        authorization-date: stacks-block-height,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-cable-listing (cable-id (string-ascii 50)))
  (map-get? cable-listings { cable-id: cable-id })
)

(define-read-only (get-standard (standard-id (string-ascii 50)))
  (map-get? standards-database { standard-id: standard-id })
)

(define-read-only (is-listing-valid (cable-id (string-ascii 50)))
  (match (map-get? cable-listings { cable-id: cable-id })
    listing (and 
      (get is-active listing)
      (is-certification-current (get expiry-date listing))
    )
    false
  )
)

(define-read-only (get-listing-history (cable-id (string-ascii 50)) (sequence uint))
  (map-get? listing-history { cable-id: cable-id, sequence: sequence })
)

(define-read-only (is-certifier-authorized (certifier principal))
  (match (map-get? authorized-certifiers { certifier: certifier })
    auth (get is-active auth)
    false
  )
)