;; Pharmaceutical Distribution Authentication System
;; Blockchain platform preventing counterfeit medications through verified distribution

;; Renamed from food safety to pharmaceutical with distribution variables
(define-constant PHARMA_REGULATOR tx-sender)
(define-constant ERR_UNAUTHORIZED_DISTRIBUTION (err u400))
(define-constant ERR_BATCH_RECORD_MISSING (err u401))
(define-constant ERR_DISTRIBUTOR_UNAUTHORIZED (err u402))
(define-constant ERR_BATCH_DATA_INVALID (err u403))
(define-constant ERR_QUALITY_THRESHOLD_FAILED (err u404))
(define-constant ERR_LICENSE_EXPIRED (err u405))
(define-constant ERR_ROUTE_BLOCKED (err u406))

(define-data-var next-batch-sequence uint u1)
(define-data-var distribution-tracking-active bool true)
(define-data-var minimum-quality-threshold uint u88)
(define-data-var distributor-license-validity-blocks uint u4380)

(define-map pharma-batch-records
  { batch-sequence: uint }
  {
    drug-hash-identifier: (buff 32),
    drug-classification: (string-ascii 90),
    manufacturer-node: principal,
    batch-route-status: (string-ascii 80),
    manufacture-date: uint,
    final-verification-date: uint,
    verification-count: uint,
    quality-grade: uint
  }
)

(define-map distribution-checkpoints
  { batch-sequence: uint, checkpoint-sequence: uint }
  {
    checkpoint-route-type: (string-ascii 80),
    distributor-node: principal,
    distribution-warehouse: (string-ascii 140),
    checkpoint-verification-date: uint,
    quality-certification: uint,
    is-route-verified: bool,
    batch-identifier-hash: (buff 32)
  }
)

(define-map licensed-distributors
  { distributor-node: principal }
  {
    distributor-legal-entity: (string-ascii 140),
    distribution-specialty: (string-ascii 80),
    license-tier: uint,
    is-licensed: bool,
    distributions-completed: uint,
    license-renewal-date: uint
  }
)

(define-map pharma-route-tracking
  { batch-sequence: uint }
  {
    origin-pharmacy: (string-ascii 140),
    route-initialization-date: uint,
    destination-pharmacy: (string-ascii 140),
    delivery-confirmation-date: uint,
    is-route-compromised: bool
  }
)

(define-private (validate-text-140 (input (string-ascii 140)))
  (and (> (len input) u0) (<= (len input) u140))
)

(define-private (validate-text-90 (input (string-ascii 90)))
  (and (> (len input) u0) (<= (len input) u90))
)

(define-private (validate-text-80 (input (string-ascii 80)))
  (and (> (len input) u0) (<= (len input) u80))
)

(define-private (validate-quality-grade (grade uint))
  (and (>= grade u0) (<= grade u100))
)

(define-private (validate-distributor-address (address principal))
  (not (is-eq address 'SP000000000000000000002Q6VF78))
)

(define-private (validate-batch-registered (batch-sequence uint))
  (is-some (map-get? pharma-batch-records { batch-sequence: batch-sequence }))
)

(define-private (validate-distribution-enabled)
  (var-get distribution-tracking-active)
)

(define-private (validate-license-tier (tier uint))
  (and (>= tier u1) (<= tier u5))
)

(define-private (validate-batch-hash-identifier (hash (buff 32)))
  (> (len hash) u0)
)

(define-private (validate-delivery-date (date uint))
  (> date stacks-block-height)
)

(define-private (validate-batch-sequence (batch-sequence uint))
  (and (> batch-sequence u0) (< batch-sequence (var-get next-batch-sequence)))
)

(define-public (license-distributor 
  (distributor-node principal) 
  (distributor-legal-entity (string-ascii 140)) 
  (distribution-specialty (string-ascii 80))
  (license-tier uint))
  (begin
    (asserts! (is-eq tx-sender PHARMA_REGULATOR) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (validate-distribution-enabled) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (validate-distributor-address distributor-node) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-140 distributor-legal-entity) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-80 distribution-specialty) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-license-tier license-tier) ERR_BATCH_DATA_INVALID)
    
    (ok (map-set licensed-distributors
      { distributor-node: distributor-node }
      { 
        distributor-legal-entity: distributor-legal-entity, 
        distribution-specialty: distribution-specialty,
        license-tier: license-tier,
        is-licensed: true,
        distributions-completed: u0,
        license-renewal-date: stacks-block-height
      }
    ))
  )
)

(define-public (halt-distribution-tracking)
  (begin
    (asserts! (is-eq tx-sender PHARMA_REGULATOR) ERR_UNAUTHORIZED_DISTRIBUTION)
    (var-set distribution-tracking-active false)
    (ok true)
  )
)

(define-public (activate-distribution-tracking)
  (begin
    (asserts! (is-eq tx-sender PHARMA_REGULATOR) ERR_UNAUTHORIZED_DISTRIBUTION)
    (var-set distribution-tracking-active true)
    (ok true)
  )
)

(define-public (register-distribution-route 
  (batch-sequence uint)
  (origin-pharmacy (string-ascii 140))
  (destination-pharmacy (string-ascii 140))
  (delivery-confirmation-date uint))
  (begin
    (asserts! (validate-distribution-enabled) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (validate-batch-registered batch-sequence) ERR_BATCH_RECORD_MISSING)
    (asserts! (is-licensed-distributor tx-sender) ERR_DISTRIBUTOR_UNAUTHORIZED)
    (asserts! (validate-text-140 origin-pharmacy) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-140 destination-pharmacy) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-delivery-date delivery-confirmation-date) ERR_BATCH_DATA_INVALID)
    
    (ok (map-set pharma-route-tracking
      { batch-sequence: batch-sequence }
      {
        origin-pharmacy: origin-pharmacy,
        route-initialization-date: stacks-block-height,
        destination-pharmacy: destination-pharmacy,
        delivery-confirmation-date: delivery-confirmation-date,
        is-route-compromised: false
      }
    ))
  )
)

(define-public (create-pharma-batch 
  (drug-hash-identifier (buff 32))
  (drug-classification (string-ascii 90))
  (quality-grade uint))
  (let ((batch-sequence (var-get next-batch-sequence)))
    (asserts! (validate-distribution-enabled) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (is-licensed-distributor tx-sender) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (validate-batch-hash-identifier drug-hash-identifier) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-90 drug-classification) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-quality-grade quality-grade) ERR_BATCH_DATA_INVALID)
    (asserts! (>= quality-grade (var-get minimum-quality-threshold)) ERR_QUALITY_THRESHOLD_FAILED)
    
    (map-set pharma-batch-records
      { batch-sequence: batch-sequence }
      {
        drug-hash-identifier: drug-hash-identifier,
        drug-classification: drug-classification,
        manufacturer-node: tx-sender,
        batch-route-status: "created",
        manufacture-date: stacks-block-height,
        final-verification-date: stacks-block-height,
        verification-count: u0,
        quality-grade: quality-grade
      }
    )
    
    (map-set distribution-checkpoints
      { batch-sequence: batch-sequence, checkpoint-sequence: u0 }
      {
        checkpoint-route-type: "initial-manufacturing",
        distributor-node: tx-sender,
        distribution-warehouse: "Manufacturing Facility",
        checkpoint-verification-date: stacks-block-height,
        quality-certification: quality-grade,
        is-route-verified: true,
        batch-identifier-hash: drug-hash-identifier
      }
    )
    
    (var-set next-batch-sequence (+ batch-sequence u1))
    (ok batch-sequence)
  )
)

(define-public (add-distribution-checkpoint 
  (batch-sequence uint) 
  (checkpoint-route-type (string-ascii 80)) 
  (distribution-warehouse (string-ascii 140)) 
  (quality-certification uint)
  (batch-identifier-hash (buff 32)))
  (let ((checkpoint-sequence (+ (get-checkpoint-total batch-sequence) u1))
        (batch-data (unwrap! (map-get? pharma-batch-records { batch-sequence: batch-sequence }) ERR_BATCH_RECORD_MISSING)))
    (asserts! (validate-distribution-enabled) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (is-licensed-distributor tx-sender) ERR_DISTRIBUTOR_UNAUTHORIZED)
    (asserts! (validate-batch-sequence batch-sequence) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-80 checkpoint-route-type) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-140 distribution-warehouse) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-quality-grade quality-certification) ERR_BATCH_DATA_INVALID)
    (asserts! (>= quality-certification (var-get minimum-quality-threshold)) ERR_QUALITY_THRESHOLD_FAILED)
    (asserts! (validate-batch-hash-identifier batch-identifier-hash) ERR_BATCH_DATA_INVALID)
    
    (map-set distribution-checkpoints
      { batch-sequence: batch-sequence, checkpoint-sequence: checkpoint-sequence }
      {
        checkpoint-route-type: checkpoint-route-type,
        distributor-node: tx-sender,
        distribution-warehouse: distribution-warehouse,
        checkpoint-verification-date: stacks-block-height,
        quality-certification: quality-certification,
        is-route-verified: (>= quality-certification (var-get minimum-quality-threshold)),
        batch-identifier-hash: batch-identifier-hash
      }
    )
    
    (map-set pharma-batch-records
      { batch-sequence: batch-sequence }
      (merge batch-data
             { 
               batch-route-status: checkpoint-route-type,
               final-verification-date: stacks-block-height,
               verification-count: (+ (get verification-count batch-data) u1),
               quality-grade: quality-certification
             })
    )
    
    (map-set licensed-distributors
      { distributor-node: tx-sender }
      (merge (unwrap-panic (map-get? licensed-distributors { distributor-node: tx-sender }))
             { distributions-completed: (+ (get distributions-completed (unwrap-panic (map-get? licensed-distributors { distributor-node: tx-sender }))) u1) })
    )
    
    (ok checkpoint-sequence)
  )
)

(define-public (initiate-batch-seizure (batch-sequence uint) (seizure-justification (string-ascii 140)))
  (let ((batch-data (unwrap! (map-get? pharma-batch-records { batch-sequence: batch-sequence }) ERR_BATCH_RECORD_MISSING)))
    (asserts! (validate-distribution-enabled) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (or (is-eq tx-sender PHARMA_REGULATOR) 
                  (is-eq tx-sender (get manufacturer-node batch-data))) ERR_UNAUTHORIZED_DISTRIBUTION)
    (asserts! (validate-batch-sequence batch-sequence) ERR_BATCH_DATA_INVALID)
    (asserts! (validate-text-140 seizure-justification) ERR_BATCH_DATA_INVALID)
    
    (map-set pharma-route-tracking
      { batch-sequence: batch-sequence }
      (merge (default-to 
               { origin-pharmacy: "Unknown", route-initialization-date: u0, destination-pharmacy: "Unknown", delivery-confirmation-date: u0, is-route-compromised: false }
               (map-get? pharma-route-tracking { batch-sequence: batch-sequence }))
             { is-route-compromised: true })
    )
    
    (map-set pharma-batch-records
      { batch-sequence: batch-sequence }
      (merge batch-data { batch-route-status: "seized" })
    )
    
    (ok true)
  )
)

(define-read-only (get-pharma-batch (batch-sequence uint))
  (map-get? pharma-batch-records { batch-sequence: batch-sequence })
)

(define-read-only (get-distribution-checkpoint (batch-sequence uint) (checkpoint-sequence uint))
  (map-get? distribution-checkpoints { batch-sequence: batch-sequence, checkpoint-sequence: checkpoint-sequence })
)

(define-read-only (get-pharma-route (batch-sequence uint))
  (map-get? pharma-route-tracking { batch-sequence: batch-sequence })
)

(define-read-only (is-licensed-distributor (distributor-node principal))
  (match (map-get? licensed-distributors { distributor-node: distributor-node })
    dist-data (and (get is-licensed dist-data) 
                       (< (- stacks-block-height (get license-renewal-date dist-data)) (var-get distributor-license-validity-blocks)))
    false
  )
)

(define-read-only (get-distributor-license (distributor-node principal))
  (map-get? licensed-distributors { distributor-node: distributor-node })
)

(define-read-only (get-checkpoint-total (batch-sequence uint))
  (match (map-get? pharma-batch-records { batch-sequence: batch-sequence })
    batch-data (get verification-count batch-data)
    u0
  )
)

(define-read-only (get-distribution-configuration)
  {
    is-enabled: (var-get distribution-tracking-active),
    next-batch-sequence: (var-get next-batch-sequence),
    minimum-quality-threshold: (var-get minimum-quality-threshold),
    distributor-license-validity: (var-get distributor-license-validity-blocks)
  }
)

(define-read-only (verify-pharma-batch-authenticity (batch-sequence uint))
  (let ((batch-data (map-get? pharma-batch-records { batch-sequence: batch-sequence }))
        (route-data (map-get? pharma-route-tracking { batch-sequence: batch-sequence })))
    (match batch-data
      batch (and (>= (get quality-grade batch) (var-get minimum-quality-threshold))
                (> (get verification-count batch) u0)
                (< (- stacks-block-height (get final-verification-date batch)) (var-get distributor-license-validity-blocks))
                (match route-data
                  route (not (get is-route-compromised route))
                  true))
      false
    )
  )
)

(define-read-only (check-batch-quality-status (batch-sequence uint))
  (let ((batch-data (map-get? pharma-batch-records { batch-sequence: batch-sequence })))
    (match batch-data
      batch (< (get quality-grade batch) (var-get minimum-quality-threshold))
      true
    )
  )
)

(define-read-only (get-batch-seizure-status (batch-sequence uint))
  (match (map-get? pharma-route-tracking { batch-sequence: batch-sequence })
    route-data (get is-route-compromised route-data)
    false
  )
)
