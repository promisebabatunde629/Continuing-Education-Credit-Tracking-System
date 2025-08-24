;; Course Provider Management Contract
;; Manages authorized education providers and their course offerings

;; Error codes
(define-constant ERR-NOT-AUTHORIZED (err u200))
(define-constant ERR-INVALID-PROVIDER (err u201))
(define-constant ERR-PROVIDER-EXISTS (err u202))
(define-constant ERR-PROVIDER-NOT-FOUND (err u203))
(define-constant ERR-INVALID-INPUT (err u204))
(define-constant ERR-COURSE-NOT-FOUND (err u205))
(define-constant ERR-COURSE-EXISTS (err u206))
(define-constant ERR-PROVIDER-NOT-AUTHORIZED (err u207))
(define-constant ERR-INVALID-STATE (err u208))

;; Contract owner
(define-constant CONTRACT-OWNER tx-sender)

;; Data structures

;; Course provider registry
(define-map course-providers
  { provider-id: principal }
  {
    provider-name: (string-ascii 200),
    contact-email: (string-ascii 100),
    website: (string-ascii 200),
    accreditation-status: bool,
    accreditation-body: (string-ascii 100),
    status: (string-ascii 20),
    created-at: uint,
    updated-at: uint
  }
)

;; Provider authorization by state
(define-map provider-state-authorization
  { provider-id: principal, state: (string-ascii 2) }
  {
    authorization-number: (string-ascii 50),
    authorized-date: uint,
    expiration-date: uint,
    status: (string-ascii 20)
  }
)

;; Course catalog
(define-map courses
  { provider-id: principal, course-id: (string-ascii 100) }
  {
    course-title: (string-ascii 200),
    course-description: (string-ascii 500),
    credit-hours: uint,
    license-types: (list 10 (string-ascii 100)),
    approved-states: (list 50 (string-ascii 2)),
    course-category: (string-ascii 100),
    difficulty-level: (string-ascii 20),
    duration-hours: uint,
    price: uint,
    status: (string-ascii 20),
    created-at: uint,
    updated-at: uint
  }
)

;; Course approval tracking
(define-map course-approvals
  { provider-id: principal, course-id: (string-ascii 100), state: (string-ascii 2) }
  {
    approval-date: uint,
    approval-authority: (string-ascii 100),
    approval-number: (string-ascii 50),
    expiration-date: uint,
    status: (string-ascii 20)
  }
)

;; Provider performance metrics
(define-map provider-metrics
  { provider-id: principal }
  {
    total-courses: uint,
    total-completions: uint,
    average-rating: uint,
    compliance-score: uint,
    last-audit-date: uint,
    next-audit-date: uint
  }
)

;; Public functions

;; Register as a course provider
(define-public (register-provider
  (provider-name (string-ascii 200))
  (contact-email (string-ascii 100))
  (website (string-ascii 200))
  (accreditation-body (string-ascii 100)))
  (let ((provider-id tx-sender)
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    ;; Validate inputs
    (asserts! (> (len provider-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len contact-email) u0) ERR-INVALID-INPUT)
    (asserts! (> (len website) u0) ERR-INVALID-INPUT)
    (asserts! (> (len accreditation-body) u0) ERR-INVALID-INPUT)

    ;; Check if provider already exists
    (asserts! (is-none (map-get? course-providers { provider-id: provider-id })) ERR-PROVIDER-EXISTS)

    ;; Register the provider
    (map-set course-providers
      { provider-id: provider-id }
      {
        provider-name: provider-name,
        contact-email: contact-email,
        website: website,
        accreditation-status: false,
        accreditation-body: accreditation-body,
        status: "pending",
        created-at: current-time,
        updated-at: current-time
      })

    ;; Initialize provider metrics
    (map-set provider-metrics
      { provider-id: provider-id }
      {
        total-courses: u0,
        total-completions: u0,
        average-rating: u0,
        compliance-score: u100,
        last-audit-date: current-time,
        next-audit-date: (+ current-time u31536000) ;; One year from now
      })

    (ok provider-id)))

;; Update provider information
(define-public (update-provider
  (provider-name (string-ascii 200))
  (contact-email (string-ascii 100))
  (website (string-ascii 200)))
  (let ((provider-id tx-sender)
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (existing-provider (unwrap! (map-get? course-providers { provider-id: provider-id }) ERR-PROVIDER-NOT-FOUND)))
    ;; Validate inputs
    (asserts! (> (len provider-name) u0) ERR-INVALID-INPUT)
    (asserts! (> (len contact-email) u0) ERR-INVALID-INPUT)
    (asserts! (> (len website) u0) ERR-INVALID-INPUT)

    ;; Update provider information
    (map-set course-providers
      { provider-id: provider-id }
      (merge existing-provider {
        provider-name: provider-name,
        contact-email: contact-email,
        website: website,
        updated-at: current-time
      }))

    (ok true)))

;; Add a new course
(define-public (add-course
  (course-id (string-ascii 100))
  (course-title (string-ascii 200))
  (course-description (string-ascii 500))
  (credit-hours uint)
  (license-types (list 10 (string-ascii 100)))
  (course-category (string-ascii 100))
  (difficulty-level (string-ascii 20))
  (duration-hours uint)
  (price uint))
  (let ((provider-id tx-sender)
        (current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    ;; Validate inputs
    (asserts! (> (len course-id) u0) ERR-INVALID-INPUT)
    (asserts! (> (len course-title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len course-description) u0) ERR-INVALID-INPUT)
    (asserts! (> credit-hours u0) ERR-INVALID-INPUT)
    (asserts! (> (len license-types) u0) ERR-INVALID-INPUT)
    (asserts! (> (len course-category) u0) ERR-INVALID-INPUT)
    (asserts! (> duration-hours u0) ERR-INVALID-INPUT)

    ;; Check if provider exists and is authorized
    (asserts! (is-some (map-get? course-providers { provider-id: provider-id })) ERR-PROVIDER-NOT-FOUND)

    ;; Check if course already exists
    (asserts! (is-none (map-get? courses { provider-id: provider-id, course-id: course-id })) ERR-COURSE-EXISTS)

    ;; Add the course
    (map-set courses
      { provider-id: provider-id, course-id: course-id }
      {
        course-title: course-title,
        course-description: course-description,
        credit-hours: credit-hours,
        license-types: license-types,
        approved-states: (list),
        course-category: course-category,
        difficulty-level: difficulty-level,
        duration-hours: duration-hours,
        price: price,
        status: "pending",
        created-at: current-time,
        updated-at: current-time
      })

    ;; Update provider metrics
    (match (map-get? provider-metrics { provider-id: provider-id })
      existing-metrics (map-set provider-metrics
        { provider-id: provider-id }
        (merge existing-metrics {
          total-courses: (+ (get total-courses existing-metrics) u1)
        }))
      true)

    (ok course-id)))

;; Update course information
(define-public (update-course
  (course-id (string-ascii 100))
  (course-title (string-ascii 200))
  (course-description (string-ascii 500))
  (credit-hours uint)
  (price uint))
  (let ((provider-id tx-sender)
        (current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (existing-course (unwrap! (map-get? courses { provider-id: provider-id, course-id: course-id }) ERR-COURSE-NOT-FOUND)))
    ;; Validate inputs
    (asserts! (> (len course-title) u0) ERR-INVALID-INPUT)
    (asserts! (> (len course-description) u0) ERR-INVALID-INPUT)
    (asserts! (> credit-hours u0) ERR-INVALID-INPUT)

    ;; Update course
    (map-set courses
      { provider-id: provider-id, course-id: course-id }
      (merge existing-course {
        course-title: course-title,
        course-description: course-description,
        credit-hours: credit-hours,
        price: price,
        updated-at: current-time
      }))

    (ok true)))

;; Administrative functions (contract owner only)

;; Approve a provider
(define-public (approve-provider (provider-id principal))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (existing-provider (unwrap! (map-get? course-providers { provider-id: provider-id }) ERR-PROVIDER-NOT-FOUND)))
    ;; Only contract owner can approve providers
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update provider status
    (map-set course-providers
      { provider-id: provider-id }
      (merge existing-provider {
        accreditation-status: true,
        status: "approved",
        updated-at: current-time
      }))

    (ok true)))

;; Authorize provider for a specific state
(define-public (authorize-provider-for-state
  (provider-id principal)
  (state (string-ascii 2))
  (authorization-number (string-ascii 50))
  (expiration-date uint))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    ;; Only contract owner can authorize providers
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Validate inputs
    (asserts! (is-eq (len state) u2) ERR-INVALID-INPUT)
    (asserts! (> (len authorization-number) u0) ERR-INVALID-INPUT)
    (asserts! (> expiration-date current-time) ERR-INVALID-INPUT)

    ;; Check if provider exists
    (asserts! (is-some (map-get? course-providers { provider-id: provider-id })) ERR-PROVIDER-NOT-FOUND)

    ;; Add state authorization
    (map-set provider-state-authorization
      { provider-id: provider-id, state: state }
      {
        authorization-number: authorization-number,
        authorized-date: current-time,
        expiration-date: expiration-date,
        status: "active"
      })

    (ok true)))

;; Approve course for a specific state
(define-public (approve-course-for-state
  (provider-id principal)
  (course-id (string-ascii 100))
  (state (string-ascii 2))
  (approval-authority (string-ascii 100))
  (approval-number (string-ascii 50))
  (expiration-date uint))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (existing-course (unwrap! (map-get? courses { provider-id: provider-id, course-id: course-id }) ERR-COURSE-NOT-FOUND)))
    ;; Only contract owner can approve courses
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Validate inputs
    (asserts! (is-eq (len state) u2) ERR-INVALID-INPUT)
    (asserts! (> (len approval-authority) u0) ERR-INVALID-INPUT)
    (asserts! (> (len approval-number) u0) ERR-INVALID-INPUT)
    (asserts! (> expiration-date current-time) ERR-INVALID-INPUT)

    ;; Add course approval
    (map-set course-approvals
      { provider-id: provider-id, course-id: course-id, state: state }
      {
        approval-date: current-time,
        approval-authority: approval-authority,
        approval-number: approval-number,
        expiration-date: expiration-date,
        status: "approved"
      })

    ;; Update course approved states
    (let ((current-states (get approved-states existing-course)))
      (map-set courses
        { provider-id: provider-id, course-id: course-id }
        (merge existing-course {
          approved-states: (unwrap-panic (as-max-len? (append current-states state) u50)),
          status: "approved",
          updated-at: current-time
        })))

    (ok true)))

;; Suspend a provider
(define-public (suspend-provider (provider-id principal))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1))))
        (existing-provider (unwrap! (map-get? course-providers { provider-id: provider-id }) ERR-PROVIDER-NOT-FOUND)))
    ;; Only contract owner can suspend providers
    (asserts! (is-eq tx-sender CONTRACT-OWNER) ERR-NOT-AUTHORIZED)

    ;; Update provider status
    (map-set course-providers
      { provider-id: provider-id }
      (merge existing-provider {
        status: "suspended",
        updated-at: current-time
      }))

    (ok true)))

;; Read-only functions

;; Get provider information
(define-read-only (get-provider (provider-id principal))
  (map-get? course-providers { provider-id: provider-id }))

;; Get provider state authorization
(define-read-only (get-provider-state-authorization (provider-id principal) (state (string-ascii 2)))
  (map-get? provider-state-authorization { provider-id: provider-id, state: state }))

;; Get course information
(define-read-only (get-course (provider-id principal) (course-id (string-ascii 100)))
  (map-get? courses { provider-id: provider-id, course-id: course-id }))

;; Get course approval for state
(define-read-only (get-course-approval (provider-id principal) (course-id (string-ascii 100)) (state (string-ascii 2)))
  (map-get? course-approvals { provider-id: provider-id, course-id: course-id, state: state }))

;; Get provider metrics
(define-read-only (get-provider-metrics (provider-id principal))
  (map-get? provider-metrics { provider-id: provider-id }))

;; Check if provider is approved
(define-read-only (is-provider-approved (provider-id principal))
  (match (map-get? course-providers { provider-id: provider-id })
    provider-record (and (get accreditation-status provider-record)
                        (is-eq (get status provider-record) "approved"))
    false))

;; Check if provider is authorized for state
(define-read-only (is-provider-authorized-for-state (provider-id principal) (state (string-ascii 2)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (match (map-get? provider-state-authorization { provider-id: provider-id, state: state })
      auth-record (and (is-eq (get status auth-record) "active")
                      (> (get expiration-date auth-record) current-time))
      false)))

;; Check if course is approved for state
(define-read-only (is-course-approved-for-state (provider-id principal) (course-id (string-ascii 100)) (state (string-ascii 2)))
  (let ((current-time (unwrap-panic (get-block-info? time (- block-height u1)))))
    (match (map-get? course-approvals { provider-id: provider-id, course-id: course-id, state: state })
      approval-record (and (is-eq (get status approval-record) "approved")
                          (> (get expiration-date approval-record) current-time))
      false)))

;; Utility functions

;; Check if provider exists
(define-read-only (provider-exists (provider-id principal))
  (is-some (map-get? course-providers { provider-id: provider-id })))

;; Check if course exists
(define-read-only (course-exists (provider-id principal) (course-id (string-ascii 100)))
  (is-some (map-get? courses { provider-id: provider-id, course-id: course-id })))

;; Get provider status
(define-read-only (get-provider-status (provider-id principal))
  (match (map-get? course-providers { provider-id: provider-id })
    provider-record (get status provider-record)
    "not-found"))

;; Get course status
(define-read-only (get-course-status (provider-id principal) (course-id (string-ascii 100)))
  (match (map-get? courses { provider-id: provider-id, course-id: course-id })
    course-record (get status course-record)
    "not-found"))
