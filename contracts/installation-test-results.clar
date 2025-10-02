;; Installation Test Results Contract
;; Manages electrical testing records and certifications

;; Error constants
(define-constant ERR-UNAUTHORIZED (err u401))
(define-constant ERR-NOT-FOUND (err u404))
(define-constant ERR-ALREADY-EXISTS (err u409))
(define-constant ERR-INVALID-INPUT (err u400))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Test thresholds
(define-constant MIN-INSULATION-RESISTANCE u1000000) ;; 1 MOhm minimum
(define-constant MAX-CONTINUITY-RESISTANCE u100) ;; 100 mOhm maximum

;; Insulation resistance tests
(define-map insulation-tests
  { test-id: (string-ascii 50) }
  {
    circuit-id: (string-ascii 50),
    test-voltage: uint,
    resistance-value: uint,
    test-duration: uint,
    temperature: uint,
    humidity: uint,
    test-date: uint,
    technician: principal,
    equipment-id: (string-ascii 50),
    test-status: (string-ascii 20),
    notes: (string-ascii 300)
  }
)

;; Continuity tests
(define-map continuity-tests
  { test-id: (string-ascii 50) }
  {
    circuit-id: (string-ascii 50),
    conductor-pairs: (list 10 (string-ascii 20)),
    resistance-readings: (list 10 uint),
    test-current: uint,
    test-date: uint,
    technician: principal,
    equipment-id: (string-ascii 50),
    overall-result: (string-ascii 20),
    notes: (string-ascii 300)
  }
)

;; PoE tests
(define-map poe-tests
  { test-id: (string-ascii 50) }
  {
    circuit-id: (string-ascii 50),
    poe-type: (string-ascii 20),
    supply-voltage: uint,
    load-current: uint,
    power-consumption: uint,
    cable-length: uint,
    test-date: uint,
    technician: principal,
    poe-equipment: (string-ascii 100),
    test-result: (string-ascii 20),
    notes: (string-ascii 300)
  }
)

;; Test reports
(define-map test-reports
  { report-id: (string-ascii 50) }
  {
    circuit-id: (string-ascii 50),
    installation-id: (string-ascii 50),
    test-types: (list 10 (string-ascii 30)),
    overall-status: (string-ascii 20),
    completion-date: uint,
    report-technician: principal,
    customer-acceptance: bool,
    warranty-period: uint,
    recommendations: (string-ascii 500)
  }
)

;; Authorized testers
(define-map authorized-testers
  { tester: principal }
  {
    certification-level: (string-ascii 50),
    organization: (string-ascii 100),
    certification-expiry: uint,
    is-active: bool
  }
)

;; Private helper functions
(define-private (is-authorized-tester (tester principal))
  (or 
    (is-eq tester CONTRACT-OWNER)
    (match (map-get? authorized-testers { tester: tester })
      auth (and (get is-active auth) (> (get certification-expiry auth) stacks-block-height))
      false
    )
  )
)

(define-private (evaluate-insulation-result (resistance uint))
  (if (>= resistance MIN-INSULATION-RESISTANCE) "PASS" "FAIL")
)

;; Public functions
(define-public (record-insulation-test
  (test-id (string-ascii 50))
  (circuit-id (string-ascii 50))
  (test-voltage uint)
  (resistance-value uint)
  (test-duration uint)
  (temperature uint)
  (humidity uint)
  (equipment-id (string-ascii 50))
  (notes (string-ascii 300))
)
  (begin
    (asserts! (is-authorized-tester tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? insulation-tests { test-id: test-id })) ERR-ALREADY-EXISTS)
    
    (let ((test-status (evaluate-insulation-result resistance-value)))
      (map-set insulation-tests
        { test-id: test-id }
        {
          circuit-id: circuit-id,
          test-voltage: test-voltage,
          resistance-value: resistance-value,
          test-duration: test-duration,
          temperature: temperature,
          humidity: humidity,
          test-date: stacks-block-height,
          technician: tx-sender,
          equipment-id: equipment-id,
          test-status: test-status,
          notes: notes
        }
      )
      (ok test-id)
    )
  )
)

(define-public (record-poe-test
  (test-id (string-ascii 50))
  (circuit-id (string-ascii 50))
  (poe-type (string-ascii 20))
  (supply-voltage uint)
  (load-current uint)
  (power-consumption uint)
  (cable-length uint)
  (poe-equipment (string-ascii 100))
  (notes (string-ascii 300))
)
  (begin
    (asserts! (is-authorized-tester tx-sender) ERR-UNAUTHORIZED)
    (asserts! (is-none (map-get? poe-tests { test-id: test-id })) ERR-ALREADY-EXISTS)
    
    (map-set poe-tests
      { test-id: test-id }
      {
        circuit-id: circuit-id,
        poe-type: poe-type,
        supply-voltage: supply-voltage,
        load-current: load-current,
        power-consumption: power-consumption,
        cable-length: cable-length,
        test-date: stacks-block-height,
        technician: tx-sender,
        poe-equipment: poe-equipment,
        test-result: "PASS",
        notes: notes
      }
    )
    (ok test-id)
  )
)

(define-public (authorize-tester
  (tester principal)
  (cert-level (string-ascii 50))
  (organization (string-ascii 100))
  (cert-expiry uint)
)
  (begin
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-UNAUTHORIZED)
    (map-set authorized-testers
      { tester: tester }
      {
        certification-level: cert-level,
        organization: organization,
        certification-expiry: cert-expiry,
        is-active: true
      }
    )
    (ok true)
  )
)

;; Read-only functions
(define-read-only (get-insulation-test (test-id (string-ascii 50)))
  (map-get? insulation-tests { test-id: test-id })
)

(define-read-only (get-poe-test (test-id (string-ascii 50)))
  (map-get? poe-tests { test-id: test-id })
)

(define-read-only (get-test-report (report-id (string-ascii 50)))
  (map-get? test-reports { report-id: report-id })
)

(define-read-only (is-tester-authorized (tester principal))
  (is-authorized-tester tester)
)