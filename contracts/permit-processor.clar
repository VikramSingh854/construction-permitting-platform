;; permit-processor
;; Handles permit applications, validates completeness, routes to departments,
;; performs automated code compliance checks, calculates fees, and issues permits

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-status (err u105))

;; Permit status constants
(define-constant status-submitted u1)
(define-constant status-under-review u2)
(define-constant status-revision-requested u3)
(define-constant status-approved u4)
(define-constant status-rejected u5)
(define-constant status-issued u6)

;; Data Variables
(define-data-var permit-counter uint u0)
(define-data-var review-counter uint u0)
(define-data-var fee-schedule-counter uint u0)

;; Data Maps

;; Permit applications
(define-map permit-applications
  { permit-id: uint }
  {
    applicant: principal,
    permit-type: (string-ascii 50),
    project-address: (string-ascii 200),
    project-description: (string-ascii 500),
    project-valuation: uint,
    contractor-license: (string-ascii 50),
    site-plan-hash: (string-ascii 100),
    engineering-docs-hash: (string-ascii 100),
    submission-date: uint,
    status: uint,
    permit-number: (optional (string-ascii 50))
  }
)

;; Contractor license verification
(define-map contractor-licenses
  { license-number: (string-ascii 50) }
  {
    contractor-name: (string-ascii 100),
    license-type: (string-ascii 50),
    expiration-date: uint,
    is-valid: bool,
    specialties: (string-ascii 200)
  }
)

;; Code compliance checks
(define-map compliance-checks
  { permit-id: uint, check-type: (string-ascii 50) }
  {
    check-description: (string-ascii 300),
    is-compliant: bool,
    violation-details: (string-ascii 500),
    checked-at: uint,
    checked-by: principal
  }
)

;; Department reviews
(define-map department-reviews
  { review-id: uint }
  {
    permit-id: uint,
    department: (string-ascii 50),
    reviewer: principal,
    status: uint,
    comments: (string-ascii 500),
    reviewed-at: uint,
    requires-revision: bool
  }
)

;; Permit routing
(define-map permit-routing
  { permit-id: uint, department: (string-ascii 50) }
  {
    routed-at: uint,
    is-required: bool,
    is-completed: bool,
    assigned-to: (optional principal)
  }
)

;; Fee schedules
(define-map fee-schedules
  { permit-type: (string-ascii 50), valuation-tier: uint }
  {
    base-fee: uint,
    percentage-fee: uint,
    additional-fees: uint,
    description: (string-ascii 200)
  }
)

;; Calculated fees
(define-map permit-fees
  { permit-id: uint }
  {
    base-fee: uint,
    valuation-fee: uint,
    additional-fees: uint,
    total-fee: uint,
    is-paid: bool,
    payment-date: (optional uint)
  }
)

;; Revision requests
(define-map revision-requests
  { permit-id: uint, revision-number: uint }
  {
    requested-by: principal,
    department: (string-ascii 50),
    request-details: (string-ascii 500),
    requested-at: uint,
    is-resolved: bool
  }
)

;; Read-only functions

(define-read-only (get-permit-application (permit-id uint))
  (ok (map-get? permit-applications { permit-id: permit-id }))
)

(define-read-only (get-contractor-license (license-number (string-ascii 50)))
  (ok (map-get? contractor-licenses { license-number: license-number }))
)

(define-read-only (get-compliance-check (permit-id uint) (check-type (string-ascii 50)))
  (ok (map-get? compliance-checks { permit-id: permit-id, check-type: check-type }))
)

(define-read-only (get-department-review (review-id uint))
  (ok (map-get? department-reviews { review-id: review-id }))
)

(define-read-only (get-permit-routing (permit-id uint) (department (string-ascii 50)))
  (ok (map-get? permit-routing { permit-id: permit-id, department: department }))
)

(define-read-only (get-permit-fees (permit-id uint))
  (ok (map-get? permit-fees { permit-id: permit-id }))
)

(define-read-only (get-fee-schedule (permit-type (string-ascii 50)) (valuation-tier uint))
  (ok (map-get? fee-schedules { permit-type: permit-type, valuation-tier: valuation-tier }))
)

(define-read-only (get-revision-request (permit-id uint) (revision-number uint))
  (ok (map-get? revision-requests { permit-id: permit-id, revision-number: revision-number }))
)

(define-read-only (get-permit-counter)
  (ok (var-get permit-counter))
)

;; Public functions

;; Submit permit application
(define-public (submit-permit-application
  (permit-type (string-ascii 50))
  (project-address (string-ascii 200))
  (project-description (string-ascii 500))
  (project-valuation uint)
  (contractor-license (string-ascii 50))
  (site-plan-hash (string-ascii 100))
  (engineering-docs-hash (string-ascii 100)))
  (let
    (
      (new-permit-id (+ (var-get permit-counter) u1))
      (license (map-get? contractor-licenses { license-number: contractor-license }))
    )
    (asserts! (> (len permit-type) u0) err-invalid-input)
    (asserts! (> (len project-address) u0) err-invalid-input)
    (asserts! (> project-valuation u0) err-invalid-input)
    (asserts! (is-some license) err-not-found)
    (asserts! (get is-valid (unwrap-panic license)) err-invalid-input)
    
    (map-set permit-applications
      { permit-id: new-permit-id }
      {
        applicant: tx-sender,
        permit-type: permit-type,
        project-address: project-address,
        project-description: project-description,
        project-valuation: project-valuation,
        contractor-license: contractor-license,
        site-plan-hash: site-plan-hash,
        engineering-docs-hash: engineering-docs-hash,
        submission-date: stacks-block-height,
        status: status-submitted,
        permit-number: none
      }
    )
    (var-set permit-counter new-permit-id)
    (ok new-permit-id)
  )
)

;; Register contractor license
(define-public (register-contractor-license
  (license-number (string-ascii 50))
  (contractor-name (string-ascii 100))
  (license-type (string-ascii 50))
  (expiration-date uint)
  (specialties (string-ascii 200)))
  (begin
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len license-number) u0) err-invalid-input)
    (asserts! (> (len contractor-name) u0) err-invalid-input)
    
    (map-set contractor-licenses
      { license-number: license-number }
      {
        contractor-name: contractor-name,
        license-type: license-type,
        expiration-date: expiration-date,
        is-valid: true,
        specialties: specialties
      }
    )
    (ok true)
  )
)

;; Perform compliance check
(define-public (perform-compliance-check
  (permit-id uint)
  (check-type (string-ascii 50))
  (check-description (string-ascii 300))
  (is-compliant bool)
  (violation-details (string-ascii 500)))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
    )
    (asserts! (> (len check-type) u0) err-invalid-input)
    
    (map-set compliance-checks
      { permit-id: permit-id, check-type: check-type }
      {
        check-description: check-description,
        is-compliant: is-compliant,
        violation-details: violation-details,
        checked-at: stacks-block-height,
        checked-by: tx-sender
      }
    )
    (ok true)
  )
)

;; Route permit to departments
(define-public (route-permit
  (permit-id uint)
  (department (string-ascii 50)))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
    )
    (asserts! (> (len department) u0) err-invalid-input)
    
    (map-set permit-routing
      { permit-id: permit-id, department: department }
      {
        routed-at: stacks-block-height,
        is-required: true,
        is-completed: false,
        assigned-to: none
      }
    )
    
    (map-set permit-applications
      { permit-id: permit-id }
      (merge permit { status: status-under-review })
    )
    (ok true)
  )
)

;; Submit department review
(define-public (submit-department-review
  (permit-id uint)
  (department (string-ascii 50))
  (review-status uint)
  (comments (string-ascii 500))
  (requires-revision bool))
  (let
    (
      (new-review-id (+ (var-get review-counter) u1))
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
      (routing (unwrap! (map-get? permit-routing { permit-id: permit-id, department: department }) err-not-found))
    )
    (map-set department-reviews
      { review-id: new-review-id }
      {
        permit-id: permit-id,
        department: department,
        reviewer: tx-sender,
        status: review-status,
        comments: comments,
        reviewed-at: stacks-block-height,
        requires-revision: requires-revision
      }
    )
    
    (map-set permit-routing
      { permit-id: permit-id, department: department }
      (merge routing { is-completed: true })
    )
    
    (var-set review-counter new-review-id)
    (ok new-review-id)
  )
)

;; Calculate permit fees
(define-public (calculate-permit-fees
  (permit-id uint)
  (base-fee uint)
  (valuation-fee uint)
  (additional-fees uint))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
      (total (+ (+ base-fee valuation-fee) additional-fees))
    )
    (map-set permit-fees
      { permit-id: permit-id }
      {
        base-fee: base-fee,
        valuation-fee: valuation-fee,
        additional-fees: additional-fees,
        total-fee: total,
        is-paid: false,
        payment-date: none
      }
    )
    (ok total)
  )
)

;; Record fee payment
(define-public (record-fee-payment (permit-id uint))
  (let
    (
      (fees (unwrap! (map-get? permit-fees { permit-id: permit-id }) err-not-found))
    )
    (map-set permit-fees
      { permit-id: permit-id }
      (merge fees { is-paid: true, payment-date: (some stacks-block-height) })
    )
    (ok true)
  )
)

;; Request revision
(define-public (request-revision
  (permit-id uint)
  (revision-number uint)
  (department (string-ascii 50))
  (request-details (string-ascii 500)))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
    )
    (map-set revision-requests
      { permit-id: permit-id, revision-number: revision-number }
      {
        requested-by: tx-sender,
        department: department,
        request-details: request-details,
        requested-at: stacks-block-height,
        is-resolved: false
      }
    )
    
    (map-set permit-applications
      { permit-id: permit-id }
      (merge permit { status: status-revision-requested })
    )
    (ok true)
  )
)

;; Approve permit
(define-public (approve-permit (permit-id uint) (permit-number (string-ascii 50)))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
      (fees (unwrap! (map-get? permit-fees { permit-id: permit-id }) err-not-found))
    )
    (asserts! (get is-paid fees) err-invalid-status)
    (asserts! (> (len permit-number) u0) err-invalid-input)
    
    (map-set permit-applications
      { permit-id: permit-id }
      (merge permit { 
        status: status-approved, 
        permit-number: (some permit-number) 
      })
    )
    (ok true)
  )
)

;; Issue permit
(define-public (issue-permit (permit-id uint))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
    )
    (asserts! (is-eq (get status permit) status-approved) err-invalid-status)
    
    (map-set permit-applications
      { permit-id: permit-id }
      (merge permit { status: status-issued })
    )
    (ok true)
  )
)

;; Reject permit
(define-public (reject-permit (permit-id uint))
  (let
    (
      (permit (unwrap! (map-get? permit-applications { permit-id: permit-id }) err-not-found))
    )
    (map-set permit-applications
      { permit-id: permit-id }
      (merge permit { status: status-rejected })
    )
    (ok true)
  )
)

;; title: permit-processor
;; version:
;; summary:
;; description:

;; traits
;;

;; token definitions
;;

;; constants
;;

;; data vars
;;

;; data maps
;;

;; public functions
;;

;; read only functions
;;

;; private functions
;;

