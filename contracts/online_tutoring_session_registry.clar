;; title: online_tutoring_session_registry
;; version: 1.0.0
;; summary: Smart contract for Online Tutoring Session Registry

(define-constant ERR-NOT-FOUND u404)
(define-constant ERR-UNAUTHORIZED u401)
(define-constant ERR-INVALID-SESSION u400)
(define-constant ERR-SESSION-EXPIRED u410)
(define-constant ERR-DUPLICATE-SESSION u409)

(define-data-var session-counter uint u0)

(define-map sessions
  { session-id: uint }
  {
    tutor: principal,
    student: principal,
    subject: (string-ascii 100),
    scheduled-block: uint,
    duration-minutes: uint,
    status: (string-ascii 20),
    created-at: uint,
    rate-per-minute: uint
  }
)

(define-map session-ratings
  { session-id: uint }
  {
    rating: uint,
    feedback: (string-ascii 256),
    rated-by: principal,
    rated-at: uint
  }
)

(define-map tutor-profiles
  { tutor: principal }
  {
    name: (string-ascii 100),
    bio: (string-ascii 500),
    total-sessions: uint,
    average-rating: uint,
    registered-at: uint
  }
)

(define-public (register-tutor (name (string-ascii 100)) (bio (string-ascii 500)))
  (let ((profile (map-get? tutor-profiles { tutor: tx-sender })))
    (if (is-some profile)
      (err ERR-DUPLICATE-SESSION)
      (begin
        (map-set tutor-profiles
          { tutor: tx-sender }
          {
            name: name,
            bio: bio,
            total-sessions: u0,
            average-rating: u0,
            registered-at: burn-block-height
          }
        )
        (ok true)
      )
    )
  )
)

(define-public (schedule-session (tutor principal) (student principal) (subject (string-ascii 100)) (scheduled-block uint) (duration-minutes uint) (rate-per-minute uint))
  (let ((session-id (+ (var-get session-counter) u1)))
    (begin
      (var-set session-counter session-id)
      (map-set sessions
        { session-id: session-id }
        {
          tutor: tutor,
          student: student,
          subject: subject,
          scheduled-block: scheduled-block,
          duration-minutes: duration-minutes,
          status: "scheduled",
          created-at: burn-block-height,
          rate-per-minute: rate-per-minute
        }
      )
      (ok session-id)
    )
  )
)

(define-public (complete-session (session-id uint))
  (let ((session (map-get? sessions { session-id: session-id })))
    (if (is-none session)
      (err ERR-NOT-FOUND)
      (let ((session-data (unwrap-panic session)))
        (if (and (is-eq tx-sender (get tutor session-data)) (is-eq (get status session-data) "scheduled"))
          (begin
            (map-set sessions
              { session-id: session-id }
              (merge session-data { status: "completed" })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      )
    )
  )
)

(define-public (rate-session (session-id uint) (rating uint) (feedback (string-ascii 256)))
  (let ((session (map-get? sessions { session-id: session-id })))
    (if (is-none session)
      (err ERR-NOT-FOUND)
      (let ((session-data (unwrap-panic session)))
        (if (and (is-eq tx-sender (get student session-data)) (is-eq (get status session-data) "completed"))
          (begin
            (map-set session-ratings
              { session-id: session-id }
              {
                rating: rating,
                feedback: feedback,
                rated-by: tx-sender,
                rated-at: burn-block-height
              }
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      )
    )
  )
)

(define-public (cancel-session (session-id uint))
  (let ((session (map-get? sessions { session-id: session-id })))
    (if (is-none session)
      (err ERR-NOT-FOUND)
      (let ((session-data (unwrap-panic session)))
        (if (or (is-eq tx-sender (get tutor session-data)) (is-eq tx-sender (get student session-data)))
          (begin
            (map-set sessions
              { session-id: session-id }
              (merge session-data { status: "cancelled" })
            )
            (ok true)
          )
          (err ERR-UNAUTHORIZED)
        )
      )
    )
  )
)

(define-read-only (get-session (session-id uint))
  (map-get? sessions { session-id: session-id })
)

(define-read-only (get-tutor-profile (tutor principal))
  (map-get? tutor-profiles { tutor: tutor })
)

(define-read-only (get-session-rating (session-id uint))
  (map-get? session-ratings { session-id: session-id })
)
