;; inspection-coordinator
;; Schedules inspections, assigns inspectors, provides field access to plans,
;; records outcomes, manages corrections, tracks progress, and generates certificates

;; Constants
(define-constant contract-owner tx-sender)
(define-constant err-owner-only (err u100))
(define-constant err-not-found (err u101))
(define-constant err-already-exists (err u102))
(define-constant err-invalid-input (err u103))
(define-constant err-unauthorized (err u104))
(define-constant err-invalid-status (err u105))

;; Inspection status constants
(define-constant status-requested u1)
(define-constant status-scheduled u2)
(define-constant status-in-progress u3)
(define-constant status-passed u4)
(define-constant status-failed u5)
(define-constant status-correction-required u6)

;; Inspection types
(define-constant type-foundation u1)
(define-constant type-framing u2)
(define-constant type-rough-in u3)
(define-constant type-final u4)

;; Data Variables
(define-data-var inspection-counter uint u0)
(define-data-var inspector-counter uint u0)
(define-data-var correction-counter uint u0)
(define-data-var certificate-counter uint u0)

;; Data Maps

;; Inspection requests
(define-map inspection-requests
  { inspection-id: uint }
  {
    permit-id: uint,
    inspection-type: uint,
    requested-by: principal,
    requested-date: uint,
    preferred-date: uint,
    project-address: (string-ascii 200),
    status: uint,
    assigned-inspector: (optional principal)
  }
)

;; Inspector registry
(define-map inspectors
  { inspector-id: uint }
  {
    inspector-address: principal,
    inspector-name: (string-ascii 100),
    specialization: (string-ascii 100),
    license-number: (string-ascii 50),
    is-active: bool,
    geographic-area: (string-ascii 100)
  }
)

;; Inspector assignments
(define-map inspector-assignments
  { inspection-id: uint }
  {
    inspector-id: uint,
    assigned-at: uint,
    scheduled-date: uint,
    estimated-duration: uint,
    notes: (string-ascii 300)
  }
)

;; Inspection outcomes
(define-map inspection-outcomes
  { inspection-id: uint }
  {
    inspector: principal,
    inspection-date: uint,
    status: uint,
    passed: bool,
    notes: (string-ascii 1000),
    photo-hash: (string-ascii 100),
    code-references: (string-ascii 300),
    next-inspection-type: (optional uint)
  }
)

;; Correction notices
(define-map correction-notices
  { notice-id: uint }
  {
    inspection-id: uint,
    permit-id: uint,
    issued-by: principal,
    violation-description: (string-ascii 500),
    required-fixes: (string-ascii 500),
    code-section: (string-ascii 100),
    issued-at: uint,
    correction-deadline: uint,
    is-resolved: bool
  }
)

;; Re-inspection tracking
(define-map reinspection-tracking
  { original-inspection-id: uint, attempt-number: uint }
  {
    reinspection-id: uint,
    scheduled-date: uint,
    previous-issues: (string-ascii 500),
    status: uint
  }
)

;; Project milestones
(define-map project-milestones
  { permit-id: uint, milestone-type: uint }
  {
    completed: bool,
    completion-date: (optional uint),
    inspection-id: (optional uint),
    verified-by: (optional principal)
  }
)

;; Field access plans
(define-map field-access-plans
  { inspection-id: uint }
  {
    approved-plans-hash: (string-ascii 100),
    previous-inspections: (string-ascii 500),
    code-requirements: (string-ascii 500),
    special-notes: (string-ascii 300)
  }
)

;; Certificates of occupancy
(define-map occupancy-certificates
  { certificate-id: uint }
  {
    permit-id: uint,
    property-address: (string-ascii 200),
    issued-to: principal,
    issued-at: uint,
    final-inspection-id: uint,
    certificate-number: (string-ascii 50),
    occupancy-type: (string-ascii 50),
    is-valid: bool
  }
)

;; Read-only functions

(define-read-only (get-inspection-request (inspection-id uint))
  (ok (map-get? inspection-requests { inspection-id: inspection-id }))
)

(define-read-only (get-inspector (inspector-id uint))
  (ok (map-get? inspectors { inspector-id: inspector-id }))
)

(define-read-only (get-inspector-assignment (inspection-id uint))
  (ok (map-get? inspector-assignments { inspection-id: inspection-id }))
)

(define-read-only (get-inspection-outcome (inspection-id uint))
  (ok (map-get? inspection-outcomes { inspection-id: inspection-id }))
)

(define-read-only (get-correction-notice (notice-id uint))
  (ok (map-get? correction-notices { notice-id: notice-id }))
)

(define-read-only (get-project-milestone (permit-id uint) (milestone-type uint))
  (ok (map-get? project-milestones { permit-id: permit-id, milestone-type: milestone-type }))
)

(define-read-only (get-field-access-plans (inspection-id uint))
  (ok (map-get? field-access-plans { inspection-id: inspection-id }))
)

(define-read-only (get-occupancy-certificate (certificate-id uint))
  (ok (map-get? occupancy-certificates { certificate-id: certificate-id }))
)

(define-read-only (get-inspection-counter)
  (ok (var-get inspection-counter))
)

;; Public functions

;; Request inspection
(define-public (request-inspection
  (permit-id uint)
  (inspection-type uint)
  (preferred-date uint)
  (project-address (string-ascii 200)))
  (let
    (
      (new-inspection-id (+ (var-get inspection-counter) u1))
    )
    (asserts! (> (len project-address) u0) err-invalid-input)
    (asserts! (<= inspection-type u4) err-invalid-input)
    (asserts! (>= inspection-type u1) err-invalid-input)
    
    (map-set inspection-requests
      { inspection-id: new-inspection-id }
      {
        permit-id: permit-id,
        inspection-type: inspection-type,
        requested-by: tx-sender,
        requested-date: stacks-block-height,
        preferred-date: preferred-date,
        project-address: project-address,
        status: status-requested,
        assigned-inspector: none
      }
    )
    (var-set inspection-counter new-inspection-id)
    (ok new-inspection-id)
  )
)

;; Register inspector
(define-public (register-inspector
  (inspector-address principal)
  (inspector-name (string-ascii 100))
  (specialization (string-ascii 100))
  (license-number (string-ascii 50))
  (geographic-area (string-ascii 100)))
  (let
    (
      (new-inspector-id (+ (var-get inspector-counter) u1))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    (asserts! (> (len inspector-name) u0) err-invalid-input)
    
    (map-set inspectors
      { inspector-id: new-inspector-id }
      {
        inspector-address: inspector-address,
        inspector-name: inspector-name,
        specialization: specialization,
        license-number: license-number,
        is-active: true,
        geographic-area: geographic-area
      }
    )
    (var-set inspector-counter new-inspector-id)
    (ok new-inspector-id)
  )
)

;; Assign inspector to inspection
(define-public (assign-inspector
  (inspection-id uint)
  (inspector-id uint)
  (scheduled-date uint)
  (estimated-duration uint)
  (notes (string-ascii 300)))
  (let
    (
      (inspection (unwrap! (map-get? inspection-requests { inspection-id: inspection-id }) err-not-found))
      (inspector (unwrap! (map-get? inspectors { inspector-id: inspector-id }) err-not-found))
    )
    (asserts! (get is-active inspector) err-invalid-input)
    
    (map-set inspector-assignments
      { inspection-id: inspection-id }
      {
        inspector-id: inspector-id,
        assigned-at: stacks-block-height,
        scheduled-date: scheduled-date,
        estimated-duration: estimated-duration,
        notes: notes
      }
    )
    
    (map-set inspection-requests
      { inspection-id: inspection-id }
      (merge inspection { 
        status: status-scheduled, 
        assigned-inspector: (some (get inspector-address inspector)) 
      })
    )
    (ok true)
  )
)

;; Provide field access to plans
(define-public (provide-field-access
  (inspection-id uint)
  (approved-plans-hash (string-ascii 100))
  (previous-inspections (string-ascii 500))
  (code-requirements (string-ascii 500))
  (special-notes (string-ascii 300)))
  (let
    (
      (inspection (unwrap! (map-get? inspection-requests { inspection-id: inspection-id }) err-not-found))
    )
    (map-set field-access-plans
      { inspection-id: inspection-id }
      {
        approved-plans-hash: approved-plans-hash,
        previous-inspections: previous-inspections,
        code-requirements: code-requirements,
        special-notes: special-notes
      }
    )
    (ok true)
  )
)

;; Record inspection outcome
(define-public (record-inspection-outcome
  (inspection-id uint)
  (passed bool)
  (notes (string-ascii 1000))
  (photo-hash (string-ascii 100))
  (code-references (string-ascii 300))
  (next-inspection-type (optional uint)))
  (let
    (
      (inspection (unwrap! (map-get? inspection-requests { inspection-id: inspection-id }) err-not-found))
      (outcome-status (if passed status-passed status-failed))
    )
    (map-set inspection-outcomes
      { inspection-id: inspection-id }
      {
        inspector: tx-sender,
        inspection-date: stacks-block-height,
        status: outcome-status,
        passed: passed,
        notes: notes,
        photo-hash: photo-hash,
        code-references: code-references,
        next-inspection-type: next-inspection-type
      }
    )
    
    (map-set inspection-requests
      { inspection-id: inspection-id }
      (merge inspection { status: outcome-status })
    )
    (ok true)
  )
)

;; Issue correction notice
(define-public (issue-correction-notice
  (inspection-id uint)
  (permit-id uint)
  (violation-description (string-ascii 500))
  (required-fixes (string-ascii 500))
  (code-section (string-ascii 100))
  (correction-deadline uint))
  (let
    (
      (new-notice-id (+ (var-get correction-counter) u1))
      (inspection (unwrap! (map-get? inspection-requests { inspection-id: inspection-id }) err-not-found))
    )
    (map-set correction-notices
      { notice-id: new-notice-id }
      {
        inspection-id: inspection-id,
        permit-id: permit-id,
        issued-by: tx-sender,
        violation-description: violation-description,
        required-fixes: required-fixes,
        code-section: code-section,
        issued-at: stacks-block-height,
        correction-deadline: correction-deadline,
        is-resolved: false
      }
    )
    
    (map-set inspection-requests
      { inspection-id: inspection-id }
      (merge inspection { status: status-correction-required })
    )
    
    (var-set correction-counter new-notice-id)
    (ok new-notice-id)
  )
)

;; Track project milestone
(define-public (track-milestone
  (permit-id uint)
  (milestone-type uint)
  (inspection-id uint))
  (let
    (
      (outcome (unwrap! (map-get? inspection-outcomes { inspection-id: inspection-id }) err-not-found))
    )
    (asserts! (get passed outcome) err-invalid-status)
    
    (map-set project-milestones
      { permit-id: permit-id, milestone-type: milestone-type }
      {
        completed: true,
        completion-date: (some stacks-block-height),
        inspection-id: (some inspection-id),
        verified-by: (some tx-sender)
      }
    )
    (ok true)
  )
)

;; Schedule re-inspection
(define-public (schedule-reinspection
  (original-inspection-id uint)
  (attempt-number uint)
  (reinspection-id uint)
  (scheduled-date uint)
  (previous-issues (string-ascii 500)))
  (let
    (
      (original (unwrap! (map-get? inspection-requests { inspection-id: original-inspection-id }) err-not-found))
    )
    (map-set reinspection-tracking
      { original-inspection-id: original-inspection-id, attempt-number: attempt-number }
      {
        reinspection-id: reinspection-id,
        scheduled-date: scheduled-date,
        previous-issues: previous-issues,
        status: status-scheduled
      }
    )
    (ok true)
  )
)

;; Generate certificate of occupancy
(define-public (generate-occupancy-certificate
  (permit-id uint)
  (property-address (string-ascii 200))
  (final-inspection-id uint)
  (certificate-number (string-ascii 50))
  (occupancy-type (string-ascii 50)))
  (let
    (
      (new-certificate-id (+ (var-get certificate-counter) u1))
      (final-inspection (unwrap! (map-get? inspection-outcomes { inspection-id: final-inspection-id }) err-not-found))
      (milestone (unwrap! (map-get? project-milestones { permit-id: permit-id, milestone-type: type-final }) err-not-found))
    )
    (asserts! (get passed final-inspection) err-invalid-status)
    (asserts! (get completed milestone) err-invalid-status)
    (asserts! (> (len certificate-number) u0) err-invalid-input)
    
    (map-set occupancy-certificates
      { certificate-id: new-certificate-id }
      {
        permit-id: permit-id,
        property-address: property-address,
        issued-to: tx-sender,
        issued-at: stacks-block-height,
        final-inspection-id: final-inspection-id,
        certificate-number: certificate-number,
        occupancy-type: occupancy-type,
        is-valid: true
      }
    )
    (var-set certificate-counter new-certificate-id)
    (ok new-certificate-id)
  )
)

;; Resolve correction notice
(define-public (resolve-correction-notice (notice-id uint))
  (let
    (
      (notice (unwrap! (map-get? correction-notices { notice-id: notice-id }) err-not-found))
    )
    (map-set correction-notices
      { notice-id: notice-id }
      (merge notice { is-resolved: true })
    )
    (ok true)
  )
)

;; Update inspector status
(define-public (update-inspector-status (inspector-id uint) (is-active bool))
  (let
    (
      (inspector (unwrap! (map-get? inspectors { inspector-id: inspector-id }) err-not-found))
    )
    (asserts! (is-eq tx-sender contract-owner) err-owner-only)
    
    (map-set inspectors
      { inspector-id: inspector-id }
      (merge inspector { is-active: is-active })
    )
    (ok true)
  )
)

;; title: inspection-coordinator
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

